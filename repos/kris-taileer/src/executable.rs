use std::fs::File;
use std::io::{self, Read, Seek, SeekFrom};

use serde::Serialize;

use crate::{Budget, Codec, Engine, Finding, Problem, Span, invalid, le16, le32, range, read_at};

#[derive(Clone, Copy, PartialEq, Eq)]
pub(crate) enum Kind {
    Pe {
        machine: u16,
        magic: u16,
    },
    Elf {
        machine: u16,
        class: u8,
        encoding: u8,
    },
}

#[derive(Clone, Debug, Serialize)]
pub struct PeImage {
    pub machine: u16,
    pub bitness: u8,
    pub image_base: u64,
    pub entry_rva: u32,
    pub entry_file_offset: Option<u64>,
    pub image_size: u32,
    pub sections: Vec<PeSection>,
    pub directories: Vec<PeDirectory>,
    pub overlay: Span,
    #[serde(skip)]
    pub(crate) nt_offset: u64,
}

#[derive(Clone, Debug, Serialize)]
pub struct PeDirectory {
    pub index: u8,
    pub address: u32,
    pub length: u32,
}

#[derive(Clone, Debug, Serialize)]
pub struct PeSection {
    pub name: String,
    pub rva: u32,
    pub virtual_size: u32,
    pub raw: Span,
    pub characteristics: u32,
}

impl PeImage {
    pub(crate) fn section_at(&self, rva: u32) -> Option<(&PeSection, u64)> {
        self.sections.iter().find_map(|section| {
            let offset = u64::from(rva.checked_sub(section.rva)?);
            (offset < section.raw.length).then_some((section, offset))
        })
    }

    pub(crate) fn directory(&self, index: u8) -> Option<&PeDirectory> {
        self.directories
            .iter()
            .find(|directory| directory.index == index)
    }
}

pub(crate) struct Executable {
    pub kind: Kind,
    pub pe: Option<PeImage>,
    extent: u64,
    pub upx_section: Option<u64>,
    pub upx_pe: Option<PackedPe>,
}

#[derive(Clone, Copy)]
pub(crate) struct PackedPe {
    pub data: Span,
    pub source_rva: u32,
    pub target_rva: u32,
    pub entry_rva: u32,
}

pub(crate) fn probe(
    input: &mut (impl Read + Seek),
    size: u64,
    prefix: &[u8; 4],
    budget: &Budget,
) -> Result<Option<Executable>, Problem> {
    if prefix == b"\x7fELF" {
        return elf(input, size, budget, false);
    }
    pe(input, size, prefix, budget)
}

fn pe(
    input: &mut (impl Read + Seek),
    size: u64,
    prefix: &[u8; 4],
    budget: &Budget,
) -> Result<Option<Executable>, Problem> {
    if !prefix.starts_with(b"MZ") || size < 64 {
        return Ok(None);
    }
    let mut ptr = [0; 4];
    read_at(input, 60, &mut ptr)?;
    let offset = u64::from(le32(&ptr, 0));
    if offset < 64 || offset + 24 > size {
        return Ok(None);
    }
    let mut coff = [0; 24];
    read_at(input, offset, &mut coff)?;
    if &coff[..4] != b"PE\0\0" {
        return Ok(None);
    }
    let count = u64::from(le16(&coff, 6));
    let optional = u64::from(le16(&coff, 20));
    let sections = offset + 24 + optional;
    let table_end = sections + count * 40;
    if count == 0 || count > 96 || optional < 64 || table_end > size {
        return Ok(None);
    }
    let mut header = [0; 240];
    let header_len = optional.min(header.len() as u64) as usize;
    read_at(input, offset + 24, &mut header[..header_len])?;
    let magic = le16(&header, 0);
    let minimum = match magic {
        0x10b => 96,
        0x20b => 112,
        _ => return Ok(None),
    };
    let headers_end = u64::from(le32(&header, 60));
    if optional < minimum || headers_end < table_end || headers_end > size {
        return Ok(None);
    }

    let mut end = headers_end;
    let mut upx0 = None;
    let mut upx1 = None;
    let mut section = [0; 40];
    let mut section_list = Vec::with_capacity(count as usize);
    input.seek(SeekFrom::Start(sections))?;
    for index in 0..count {
        budget.check_time()?;
        input.read_exact(&mut section)?;
        let length = u64::from(le32(&section, 16));
        let start = u64::from(le32(&section, 20));
        if length != 0 {
            if start < headers_end || start + length > size {
                return Ok(None);
            }
            end = end.max(start + length);
        }
        let name_end = memchr::memchr(0, &section[..8]).unwrap_or(8);
        section_list.push(PeSection {
            name: String::from_utf8_lossy(&section[..name_end]).into_owned(),
            rva: le32(&section, 12),
            virtual_size: le32(&section, 8),
            raw: Span {
                offset: start,
                length,
            },
            characteristics: le32(&section, 36),
        });
        match &section[..8] {
            b"UPX0\0\0\0\0" => upx0 = Some((sections + index * 40, le32(&section, 12))),
            b"UPX1\0\0\0\0" => {
                upx1 = Some((
                    Span {
                        offset: start,
                        length,
                    },
                    le32(&section, 12),
                ))
            }
            _ => {}
        }
    }
    let optional_fields = minimum as usize;
    let entry_rva = le32(&header, 16);
    let directory_count = (le32(&header, optional_fields - 4) as usize)
        .min((header_len - optional_fields) / 8)
        .min(16);
    let directories = (0..directory_count)
        .filter_map(|index| {
            let start = optional_fields + index * 8;
            let address = le32(&header, start);
            let length = le32(&header, start + 4);
            (address != 0 || length != 0).then_some(PeDirectory {
                index: index as u8,
                address,
                length,
            })
        })
        .collect();
    let mut pe = PeImage {
        machine: le16(&coff, 4),
        bitness: if magic == 0x20b { 64 } else { 32 },
        image_base: if magic == 0x20b {
            u64::from_le_bytes(header[24..32].try_into().unwrap())
        } else {
            u64::from(le32(&header, 28))
        },
        entry_rva,
        entry_file_offset: None,
        image_size: le32(&header, 56),
        sections: section_list,
        directories,
        overlay: Span {
            offset: end,
            length: size - end,
        },
        nt_offset: offset,
    };
    pe.entry_file_offset = pe.section_at(entry_rva).and_then(|(section, within)| {
        (section.characteristics & 0x2000_0000 != 0).then_some(section.raw.offset + within)
    });
    Ok(Some(Executable {
        kind: Kind::Pe {
            machine: le16(&coff, 4),
            magic,
        },
        pe: Some(pe),
        extent: end,
        upx_section: upx0.zip(upx1).map(|((offset, _), _)| offset),
        upx_pe: upx0
            .zip(upx1)
            .map(|((_, target_rva), (data, source_rva))| PackedPe {
                data,
                source_rva,
                target_rva,
                entry_rva: le32(&header, 16),
            }),
    }))
}

fn elf(
    input: &mut (impl Read + Seek),
    size: u64,
    budget: &Budget,
    complete_extent: bool,
) -> Result<Option<Executable>, Problem> {
    if size < 52 {
        return Ok(None);
    }
    let mut header = [0; 64];
    read_at(input, 0, &mut header[..size.min(64) as usize])?;
    let class = header[4];
    let encoding = header[5];
    if !matches!(encoding, 1 | 2) || header[6] != 1 {
        return Ok(None);
    }
    let read = |bytes: &[u8], offset: usize, width: usize| -> u64 {
        let mut number = [0; 8];
        let field = &bytes[offset..offset + width];
        if encoding == 1 {
            number[..width].copy_from_slice(field);
            u64::from_le_bytes(number)
        } else {
            number[8 - width..].copy_from_slice(field);
            u64::from_be_bytes(number)
        }
    };
    if !matches!(read(&header, 16, 2), 2 | 3) || read(&header, 20, 4) != 1 {
        return Ok(None);
    }
    let (header_size, ph_len, ph_start_at, ph_count_at, field_width) = match class {
        1 => (52, 32, 28, 44, 4),
        2 if size >= 64 => (64, 56, 32, 56, 8),
        _ => return Ok(None),
    };
    let ph_start = read(&header, ph_start_at, field_width);
    let ph_count = read(&header, ph_count_at, 2);
    if read(&header, ph_count_at - 4, 2) != header_size
        || read(&header, ph_count_at - 2, 2) != ph_len
        || ph_start < header_size
        || ph_count == 0
        || ph_count > 1024
        || ph_start
            .checked_add(ph_count * ph_len)
            .is_none_or(|end| end > size)
    {
        return Ok(None);
    }

    let mut end = ph_start + ph_count * ph_len;
    let mut has_load = false;
    let mut program = [0; 56];
    input.seek(SeekFrom::Start(ph_start))?;
    for _ in 0..ph_count {
        budget.check_time()?;
        input.read_exact(&mut program[..ph_len as usize])?;
        let kind = read(&program, 0, 4);
        if kind == 0 || kind != 1 && !complete_extent {
            continue;
        }
        let (offset_at, filesz_at) = if class == 1 { (4, 16) } else { (8, 32) };
        let offset = read(&program, offset_at, field_width);
        let len = read(&program, filesz_at, field_width);
        if kind == 1
            && (len > read(&program, filesz_at + field_width, field_width) || offset > size)
        {
            return Ok(None);
        }
        if len != 0 {
            let Some(position) = offset.checked_add(len).filter(|&position| position <= size)
            else {
                return Ok(None);
            };
            end = end.max(position);
        }
        has_load |= kind == 1;
    }
    if has_load && complete_extent {
        let (start_at, width_at, count_at, expected, payload_at) = if class == 1 {
            (32, 46, 48, 40, 16)
        } else {
            (40, 58, 60, 64, 24)
        };
        let start = read(&header, start_at, field_width);
        let width = read(&header, width_at, 2);
        let mut count = read(&header, count_at, 2);
        if start == 0 && count != 0 {
            return Ok(None);
        }
        if start != 0 {
            if start < header_size || width != expected || start.saturating_add(width) > size {
                return Ok(None);
            }
            let mut section = [0; 64];
            let section = &mut section[..width as usize];
            read_at(input, start, section)?;
            if read(section, 4, 4) != 0 {
                return Ok(None);
            }
            if count == 0 {
                count = read(section, payload_at + field_width, field_width);
            }
            if count == 0 {
                return Ok(None);
            }
            if count > 4096 {
                return Err(Problem::Limited("ELF section count"));
            }
            let Some(section_end) = start
                .checked_add(count * width)
                .filter(|&position| position <= size)
            else {
                return Ok(None);
            };
            end = end.max(section_end);
            for _ in 1..count {
                budget.check_time()?;
                input.read_exact(section)?;
                if read(section, 4, 4) == 8 {
                    continue;
                }
                let offset = read(section, payload_at, field_width);
                let len = read(section, payload_at + field_width, field_width);
                if len != 0 {
                    let Some(position) =
                        offset.checked_add(len).filter(|&position| position <= size)
                    else {
                        return Ok(None);
                    };
                    end = end.max(position);
                }
            }
        }
    }
    Ok(has_load.then_some(Executable {
        kind: Kind::Elf {
            machine: read(&header, 18, 2) as u16,
            class,
            encoding,
        },
        pe: None,
        extent: end,
        upx_section: None,
        upx_pe: None,
    }))
}

impl Engine<'_> {
    pub(crate) fn carve_executable(
        &mut self,
        id: usize,
        file: &mut File,
        size: u64,
        offset: u64,
        elf_candidate: bool,
    ) -> io::Result<()> {
        if offset == 0 {
            return Ok(());
        }
        let region = Span {
            offset,
            length: size - offset,
        };
        let mut finding = Finding::new(
            id,
            if elf_candidate {
                "embedded-elf"
            } else {
                "embedded-pe"
            },
            offset,
        );
        let mut reader = range::Reader::new(file, region, &self.budget);
        let geometry = if elf_candidate {
            elf(&mut reader, region.length, &self.budget, true)
        } else {
            pe(&mut reader, region.length, b"MZ\0\0", &self.budget)
        };
        let geometry = geometry.and_then(|result| {
            let image =
                result.ok_or_else(|| invalid("inconsistent embedded executable structure"))?;
            if let Some(pe) = image.pe.as_ref() {
                return pe_extent(
                    &mut reader,
                    pe,
                    image.extent,
                    region.length,
                    &mut self.budget,
                );
            }
            Ok(image.extent)
        });
        let limit = reader.finish(&mut self.budget);
        let result = limit
            .map_or(geometry, |reason| Err(Problem::Limited(reason)))
            .and_then(|length| {
                let span = Span { offset, length };
                finding.span = Some(span);
                let decoded = self.decode(file, span, Codec::Stored, Some(length))?;
                finding.output = Some(self.store_with_extension(
                    id,
                    decoded.output,
                    if elf_candidate { "elf" } else { "exe" },
                )?);
                finding
                    .evidence
                    .push("embedded executable header and file-backed ranges checked");
                Ok(())
            });
        if let Err(error) = result {
            finding.failed(error)?;
        }
        self.report.findings.push(finding);
        Ok(())
    }
}

fn pe_extent(
    reader: &mut (impl Read + Seek),
    pe: &PeImage,
    extent: u64,
    available: u64,
    budget: &mut Budget,
) -> Result<u64, Problem> {
    let Some(security) = pe.directory(4) else {
        return Ok(extent);
    };
    let mut position = u64::from(security.address);
    let end = position + u64::from(security.length);
    if position < extent
        || end > available
        || !position.is_multiple_of(8)
        || !end.is_multiple_of(8)
        || security.length < 8
    {
        return Err(invalid(
            "embedded PE certificate table outside image bounds",
        ));
    }
    while position < end {
        budget.charge_entry()?;
        let mut header = [0; 8];
        read_at(reader, position, &mut header)?;
        let length = u64::from(le32(&header, 0));
        if length < 8 || length.next_multiple_of(8) > end - position {
            return Err(invalid("invalid embedded PE certificate record"));
        }
        position += length.next_multiple_of(8);
    }
    Ok(end)
}
