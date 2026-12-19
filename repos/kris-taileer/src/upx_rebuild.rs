use std::fs::File;
use std::path::Path;

use serde::Serialize;

use crate::codec::{Output, write_output};
use crate::upx_pe::{Recovered, UpxHeader, UpxPeSection};
use crate::{Budget, PackedPe, PeImage, Problem, Span, invalid, le16, le32, read_at};

const MAX_FILE: u64 = 64 * 1024 * 1024;
const MAX_IMPORT_SECTION: u64 = 1024 * 1024;
const DIRECTORY_START: usize = 24 + 112;

#[derive(Debug, Serialize)]
pub struct PeFixups {
    pub filter_id: u8,
    pub branch_targets: usize,
    pub import_modules: usize,
    pub import_thunks: usize,
    pub relocations: usize,
}

pub(crate) struct Rebuilt {
    pub output: Output,
    pub fixups: PeFixups,
}

pub(crate) fn rebuild(
    input: &mut File,
    packed: &PeImage,
    layout: PackedPe,
    header: Option<&UpxHeader>,
    recovered: &mut Recovered,
    directory: &Path,
    budget: &mut Budget,
) -> Result<Rebuilt, Problem> {
    if packed.bitness != 64 || packed.machine != 0x8664 {
        return Err(unsupported(
            "native PE reconstruction currently supports AMD64",
        ));
    }
    let payload = &recovered.payload;
    let (bytes, metadata) = recovered.bytes.split_at_mut(payload.pe_metadata_offset);
    let optional_size = usize::from(le16(metadata, 20));
    let header_length = 24 + optional_size + payload.sections.len() * 40;
    let (headers, extra) = metadata.split_at_mut(header_length);
    let count = le32(headers, DIRECTORY_START - 4) as usize;
    if count > (optional_size - 112) / 8 {
        return Err(invalid("invalid recovered PE directory count"));
    }

    for (index, problem) in [(0, "exports"), (2, "resources"), (14, "CLR metadata")] {
        if data_directory(headers, count, index).length != 0 {
            return Err(unsupported(format!(
                "native PE reconstruction of {problem}"
            )));
        }
    }
    let mut image = Image {
        bytes,
        base: payload.base_rva,
        sections: &payload.sections,
    };
    let code_rva = le32(headers, 24 + 20);
    let code_size = le32(headers, 24 + 4);
    let filter = filter(input, layout, recovered.span, header, code_size)?;
    let branch_targets = undo_filter(&mut image, code_rva, code_size, filter, budget)?;

    let mut meta = &extra[..extra.len() - 4];
    let import_dir = data_directory(headers, count, 1);
    let (import_modules, import_thunks) = if import_dir.length > 20 {
        let packed_imports = read_packed_imports(input, packed, budget)?;
        let stream = take_u32(&mut meta)?;
        let names = take_u32(&mut meta)?;
        let import_table = image
            .bytes
            .get(stream as usize..)
            .ok_or_else(|| invalid("UPX import metadata offset is out of bounds"))?;
        let imports = parse_imports(import_table, &packed_imports, import_dir.length, budget)?;
        let thunks = write_imports(&mut image, import_dir, names, &imports, budget)?;
        (imports.len(), thunks)
    } else {
        (0, 0)
    };

    let reloc_dir = data_directory(headers, count, 5);
    let relocations = if reloc_dir.length != 0 && le16(headers, 22) & 1 == 0 {
        let image_base = u64::from_le_bytes(headers[48..56].try_into().unwrap());
        let (count, size) = rebuild_relocs(&mut image, reloc_dir, image_base, meta, budget)?;
        write_u32(headers, DIRECTORY_START + 5 * 8 + 4, size);
        count
    } else {
        clear_directory(headers, count, 5);
        0
    };

    let file = assemble(input, packed, headers, image, budget)?;
    let output = write_output(&file, directory, budget, None)?;
    Ok(Rebuilt {
        output,
        fixups: PeFixups {
            filter_id: filter.0,
            branch_targets,
            import_modules,
            import_thunks,
            relocations,
        },
    })
}

fn unsupported(message: impl Into<String>) -> Problem {
    Problem::Unsupported(message.into())
}

#[derive(Clone, Copy)]
struct Directory {
    rva: u32,
    length: u32,
}

fn data_directory(headers: &[u8], count: usize, index: usize) -> Directory {
    if index >= count {
        return Directory { rva: 0, length: 0 };
    }
    let start = DIRECTORY_START + index * 8;
    Directory {
        rva: le32(headers, start),
        length: le32(headers, start + 4),
    }
}

fn clear_directory(headers: &mut [u8], count: usize, index: usize) {
    if index < count {
        let offset = DIRECTORY_START + index * 8;
        headers[offset..offset + 8].fill(0);
    }
}

struct Image<'a> {
    bytes: &'a mut [u8],
    base: u32,
    sections: &'a [UpxPeSection],
}

impl Image<'_> {
    fn offset(&self, rva: u32, size: usize) -> Result<usize, Problem> {
        let offset = rva
            .checked_sub(self.base)
            .ok_or_else(|| invalid("PE RVA precedes image"))?;
        self.check_range(offset as usize, size)?;
        Ok(offset as usize)
    }

    fn check_range(&self, offset: usize, size: usize) -> Result<(), Problem> {
        if offset
            .checked_add(size)
            .is_none_or(|end| end > self.bytes.len())
        {
            return Err(invalid("PE patch extends beyond decoded image"));
        }
        if !self.sections.iter().any(|section| {
            offset
                .checked_sub(section.decoded_offset as usize)
                .is_some_and(|within| {
                    within <= section.raw_size as usize
                        && size <= section.raw_size as usize - within
                })
        }) {
            return Err(invalid("PE patch is outside a file-backed section"));
        }
        Ok(())
    }
}

fn filter(
    input: &mut File,
    layout: PackedPe,
    compressed: Span,
    header: Option<&UpxHeader>,
    code_size: u32,
) -> Result<(u8, u8), Problem> {
    if let Some(header) = header {
        return Ok((header.filter, header.filter_cto));
    }

    let tail_offset = compressed
        .offset
        .checked_sub(4)
        .ok_or_else(|| invalid("missing UPX filter metadata"))?;
    let mut tail = [0; 4];
    read_at(input, tail_offset, &mut tail)?;

    let entry = u64::from(layout.entry_rva - layout.source_rva);
    let mut stub = [0; 4096];
    let n = (layout.data.length - entry).min(stub.len() as u64) as usize;
    read_at(input, layout.data.offset + entry, &mut stub[..n])?;
    let mut filters = stub[..n].windows(15).filter(|block| {
        block[..7] == [0x56, 0x48, 0x89, 0xf7, 0x48, 0xc7, 0xc6]
            && block[11] == 0xb2
            && block[13..15] == [0x53, 0x57]
    });
    let cto = if let Some(block) = filters.next() {
        if filters.next().is_some() || le32(block, 7) != code_size {
            return Err(invalid(
                "UPX branch filter disagrees with recovered code bounds",
            ));
        }
        Some(block[12])
    } else {
        None
    };
    match (tail[0], cto) {
        (0, None) if tail[1] == 0 => Ok((0, 0)),
        (0, Some(cto)) if tail[1] == 0 => Ok((0x49, cto)),
        (0x49, Some(cto)) if tail[1] == cto => Ok((0x49, cto)),
        _ => Err(unsupported(
            "UPX code filter metadata could not be corroborated",
        )),
    }
}

fn undo_filter(
    image: &mut Image<'_>,
    code_rva: u32,
    size: u32,
    (filter, marker): (u8, u8),
    budget: &Budget,
) -> Result<usize, Problem> {
    if filter == 0 {
        return Ok(0);
    }
    if filter != 0x49 {
        return Err(unsupported(format!("UPX code filter 0x{filter:02x}")));
    }
    let offset = image.offset(code_rva, size as usize)?;
    let code = &mut image.bytes[offset..offset + size as usize];
    let mut pos = 0usize;
    let mut after_operand = 0;
    let mut changed = 0;
    let mut next_time_check = 0;
    while pos < code.len().saturating_sub(5) {
        if pos >= next_time_check {
            budget.check_time()?;
            next_time_check = pos + 16 * 1024;
        }
        let instruction = code[pos];
        let is_branch = matches!(instruction, 0xe8 | 0xe9)
            || (pos != after_operand
                && code[pos - 1] == 0x0f
                && (0x80..=0x8f).contains(&instruction));
        if is_branch && code[pos + 1] == marker {
            let operand = &mut code[pos + 1..pos + 5];
            let address = u32::from_be_bytes(operand.try_into().unwrap()) & 0x00ff_ffff;
            let delta = address.wrapping_sub((offset + pos + 1) as u32);
            operand.copy_from_slice(&delta.to_le_bytes());
            changed += 1;
            pos += 5;
            after_operand = pos;
        } else {
            pos += 1;
        }
    }
    if changed == 0 {
        return Err(invalid("UPX code filter marker has no matching branches"));
    }
    Ok(changed)
}

fn read_packed_imports(
    input: &mut File,
    packed: &PeImage,
    budget: &mut Budget,
) -> Result<Vec<u8>, Problem> {
    let (section, offset) = packed
        .directory(1)
        .and_then(|directory| packed.section_at(directory.address))
        .ok_or_else(|| invalid("packed PE import directory is outside its sections"))?;
    let length = section.raw.length - offset;
    if length > MAX_IMPORT_SECTION || length > budget.decoder_left {
        return Err(Problem::Limited("packed PE import byte budget"));
    }
    let mut bytes = vec![0; length as usize];
    read_at(input, section.raw.offset + offset, &mut bytes)?;
    budget.decoder_left -= length;
    Ok(bytes)
}

struct Import<'a> {
    dll: &'a [u8],
    offset: usize,
    symbols: Vec<Symbol>,
}

enum Symbol {
    Name(Vec<u8>),
    Ordinal(u16),
}

fn parse_imports<'a>(
    mut stream: &[u8],
    packed: &'a [u8],
    directory_len: u32,
    budget: &Budget,
) -> Result<Vec<Import<'a>>, Problem> {
    let mut modules = Vec::new();
    let mut total_symbols = 0;
    let mut name_bytes = 0;
    loop {
        budget.check_time()?;
        let dll_offset = take_u32(&mut stream)? as usize;
        if dll_offset == 0 {
            break;
        }
        if modules.len() + 2 > directory_len as usize / 20 {
            return Err(invalid("UPX import descriptors exceed the PE directory"));
        }
        let offset = take_u32(&mut stream)? as usize;
        let dll = name_at(packed, dll_offset)?;
        let mut symbols = Vec::new();
        loop {
            let marker = take(&mut stream, 1)?[0];
            let symbol = match marker {
                0 => break,
                1 => {
                    let name = name_at(stream, 0)?;
                    take(&mut stream, name.len())?;
                    name_bytes += name.len();
                    if name_bytes > 8 * 1024 * 1024 {
                        return Err(Problem::Limited("native PE import name bytes"));
                    }
                    Symbol::Name(name.to_vec())
                }
                0xff => Symbol::Ordinal(le16(take(&mut stream, 2)?, 0)),
                _ => {
                    let at = take_u32(&mut stream)? as usize;
                    let value = packed
                        .get(at..at + 8)
                        .ok_or_else(|| invalid("packed UPX ordinal is out of bounds"))?;
                    let value = u64::from_le_bytes(value.try_into().unwrap());
                    if value & !0xffff != 1 << 63 {
                        return Err(invalid("invalid packed UPX ordinal"));
                    }
                    Symbol::Ordinal(value as u16)
                }
            };
            total_symbols += 1;
            if total_symbols > 65_536 {
                return Err(Problem::Limited("native PE import count"));
            }
            symbols.push(symbol);
        }
        modules.push(Import {
            dll,
            offset,
            symbols,
        });
    }
    Ok(modules)
}

fn write_imports(
    image: &mut Image<'_>,
    directory: Directory,
    names_rva: u32,
    imports: &[Import<'_>],
    budget: &Budget,
) -> Result<usize, Problem> {
    let table = image.offset(directory.rva, (imports.len() + 1) * 20)?;
    let dlls_len = imports.iter().map(|entry| entry.dll.len()).sum::<usize>();
    let mut dll_cursor = if names_rva == 0 {
        0
    } else {
        image.offset(names_rva, dlls_len)?
    };
    let mut named_cursor = dll_cursor + dlls_len.next_multiple_of(2);
    let mut total = 0;

    for (idx, module) in imports.iter().enumerate() {
        budget.check_time()?;
        let info = table + idx * 20;
        let dll_rva = if names_rva == 0 {
            le32(image.bytes, info + 12)
        } else {
            image.base + dll_cursor as u32
        };
        let name = image.offset(dll_rva, module.dll.len())?;
        image.bytes[name..name + module.dll.len()].copy_from_slice(module.dll);
        dll_cursor += module.dll.len();

        let iat = module.offset;
        image.check_range(iat, (module.symbols.len() + 1) * 8)?;
        image.bytes[info..info + 20].fill(0);
        write_u32(image.bytes, info + 12, dll_rva);
        write_u32(image.bytes, info + 16, image.base + iat as u32);
        for (index, symbol) in module.symbols.iter().enumerate() {
            let slot = iat + index * 8;
            let thunk = match symbol {
                Symbol::Ordinal(value) => (1u64 << 63) | u64::from(*value),
                Symbol::Name(name) => {
                    let hint = if names_rva == 0 {
                        let rva =
                            u64::from_le_bytes(image.bytes[slot..slot + 8].try_into().unwrap());
                        let rva = u32::try_from(rva)
                            .map_err(|_| invalid("UPX import name RVA exceeds PE range"))?;
                        image.offset(rva, 2 + name.len())?
                    } else {
                        named_cursor = named_cursor.next_multiple_of(2);
                        image.check_range(named_cursor, 2 + name.len())?;
                        image.bytes[named_cursor..named_cursor + 2].fill(0);
                        let start = named_cursor;
                        named_cursor += 2 + name.len();
                        start
                    };
                    image.bytes[hint + 2..hint + 2 + name.len()].copy_from_slice(name.as_slice());
                    u64::from(image.base) + hint as u64
                }
            };
            image.bytes[slot..slot + 8].copy_from_slice(&thunk.to_le_bytes());
            total += 1;
        }
        let end = iat + module.symbols.len() * 8;
        image.bytes[end..end + 8].fill(0);
    }
    let end = table + imports.len() * 20;
    image.bytes[end..end + 20].fill(0);
    Ok(total)
}

fn rebuild_relocs(
    image: &mut Image<'_>,
    directory: Directory,
    image_base: u64,
    mut meta: &[u8],
    budget: &Budget,
) -> Result<(usize, u32), Problem> {
    if directory.length == 8 {
        let offset = image.offset(directory.rva, 8)?;
        image.bytes[offset..offset + 8].fill(0);
        write_u32(image.bytes, offset + 4, 8);
        return Ok((0, 8));
    }
    let stream_start = take_u32(&mut meta)? as usize;
    if take(&mut meta, 1)?[0] & !1 != 0 {
        return Err(unsupported("UPX relocation widths besides DIR64"));
    }
    let mut stream = image
        .bytes
        .get(stream_start..)
        .ok_or_else(|| invalid("UPX relocation stream offset is out of bounds"))?;
    let mut displacements = Vec::new();
    let mut offset = -4i64;
    loop {
        budget.check_time()?;
        let code = take(&mut stream, 1)?[0];
        if code == 0 {
            break;
        }
        let mut delta = u32::from(code);
        if code >= 0xf0 {
            delta = (u32::from(code & 15) << 16) | u32::from(le16(take(&mut stream, 2)?, 0));
            if delta == 0 {
                delta = take_u32(&mut stream)?;
            }
        }
        if delta < 4 || displacements.len() >= directory.length as usize / 2 {
            return Err(invalid("invalid UPX relocation delta or count"));
        }
        offset += i64::from(delta);
        if offset < 0
            || (offset as usize)
                .checked_add(8)
                .is_none_or(|end| end > stream_start)
        {
            return Err(invalid("UPX relocation target is outside its image"));
        }
        displacements.push(offset as usize);
    }

    let mut table = Vec::new();
    let mut page = None;
    let mut block_start = 0;
    for &offset in &displacements {
        budget.check_time()?;
        image.check_range(offset, 8)?;
        let relocation = &mut image.bytes[offset..offset + 8];
        let residue = u64::from_be_bytes(relocation.try_into().unwrap());
        let address = residue
            .wrapping_add(image_base)
            .wrapping_add(u64::from(image.base));
        relocation.copy_from_slice(&address.to_le_bytes());

        let rva = image.base + offset as u32;
        let next_page = rva & !0xfff;
        if page != Some(next_page) {
            if page.is_some() {
                finish_reloc_block(&mut table, block_start);
            }
            block_start = table.len();
            table.extend(next_page.to_le_bytes());
            table.extend([0; 4]);
            page = Some(next_page);
        }
        table.extend((0xa000u16 | (rva & 0xfff) as u16).to_le_bytes());
    }
    if page.is_some() {
        finish_reloc_block(&mut table, block_start);
    }
    if table.is_empty() {
        return Err(invalid("UPX relocation stream was empty"));
    }
    if table.len() > directory.length as usize {
        return Err(invalid(
            "rebuilt relocation table exceeds its original directory",
        ));
    }
    let start = image.offset(directory.rva, table.len())?;
    image.bytes[start..start + table.len()].copy_from_slice(&table);
    Ok((displacements.len(), table.len() as u32))
}

fn finish_reloc_block(bytes: &mut Vec<u8>, start: usize) {
    bytes.resize(bytes.len().next_multiple_of(4), 0);
    let size = (bytes.len() - start) as u32;
    write_u32(bytes, start + 4, size);
}

fn assemble(
    input: &mut File,
    packed: &PeImage,
    headers: &mut [u8],
    image: Image<'_>,
    budget: &mut Budget,
) -> Result<Vec<u8>, Problem> {
    let header_end = packed.nt_offset + headers.len() as u64;
    let alignment = u64::from(le32(headers, 24 + 36));
    if !alignment.is_power_of_two() || alignment > 65_536 {
        return Err(invalid("recovered PE file alignment is invalid"));
    }
    let headers_size = header_end.next_multiple_of(alignment);
    if headers_size > MAX_FILE {
        return Err(Problem::Limited("native PE rebuilt file size"));
    }
    let mut ranges = Vec::new();
    for section in image.sections {
        if section.raw_size == 0 {
            continue;
        }
        let raw_offset = u64::from(section.original_file_offset);
        let raw_size = u64::from(section.raw_size);
        if raw_offset < headers_size || !raw_offset.is_multiple_of(alignment) {
            return Err(invalid(
                "recovered PE raw section overlaps headers or is misaligned",
            ));
        }
        image.check_range(section.decoded_offset as usize, raw_size as usize)?;
        ranges.push((raw_offset, raw_size, section.decoded_offset as usize));
    }
    ranges.sort_unstable();
    let mut size = headers_size;
    for &(offset, length, _) in &ranges {
        if offset < size {
            return Err(invalid("recovered PE raw sections overlap"));
        }
        size = offset + length;
    }
    let end = size + packed.overlay.length;
    if end > MAX_FILE {
        return Err(Problem::Limited("native PE rebuilt file size"));
    }
    if end > budget.output_left {
        return Err(Problem::Limited("decompressed byte budget"));
    }
    if packed.overlay.length > budget.decoder_left {
        return Err(Problem::Limited("decoder input byte budget"));
    }
    budget.output_left -= end;

    let count = le32(headers, DIRECTORY_START - 4) as usize;
    for index in [4, 11, 12] {
        clear_directory(headers, count, index);
    }
    headers[12..20].fill(0);
    write_u32(headers, 24 + 60, headers_size as u32);
    write_u32(headers, 24 + 64, 0);
    let mut file = vec![0; end as usize];
    read_at(input, 0, &mut file[..packed.nt_offset as usize])?;
    file[packed.nt_offset as usize..header_end as usize].copy_from_slice(headers);
    for (offset, size, from) in ranges {
        budget.check_time()?;
        file[offset as usize..(offset + size) as usize]
            .copy_from_slice(&image.bytes[from..from + size as usize]);
    }
    if packed.overlay.length > 0 {
        read_at(input, packed.overlay.offset, &mut file[size as usize..])?;
        budget.decoder_left -= packed.overlay.length;
    }
    Ok(file)
}

fn take<'a>(cursor: &mut &'a [u8], count: usize) -> Result<&'a [u8], Problem> {
    let (field, rest) = cursor
        .split_at_checked(count)
        .ok_or_else(|| invalid("truncated UPX reconstruction metadata"))?;
    *cursor = rest;
    Ok(field)
}

fn take_u32(cursor: &mut &[u8]) -> Result<u32, Problem> {
    Ok(le32(take(cursor, 4)?, 0))
}

fn name_at(bytes: &[u8], offset: usize) -> Result<&[u8], Problem> {
    let text = bytes
        .get(offset..)
        .ok_or_else(|| invalid("UPX import name is out of bounds"))?;
    let end = memchr::memchr(0, &text[..text.len().min(4096)])
        .filter(|&end| end != 0)
        .ok_or_else(|| invalid("invalid UPX import name"))?;
    Ok(&text[..=end])
}

fn write_u32(bytes: &mut [u8], offset: usize, value: u32) {
    bytes[offset..offset + 4].copy_from_slice(&value.to_le_bytes());
}
