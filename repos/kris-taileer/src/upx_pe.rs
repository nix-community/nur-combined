use std::fs::File;

use serde::Serialize;

use crate::executable::{Kind, PackedPe};
use crate::nrv::{self, Method};
use crate::{Budget, Problem, Span, invalid, le16, le32, read_at};

const HEADER_SIZE: usize = 32;

#[derive(Debug, Serialize)]
pub struct UpxHeader {
    pub offset: u64,
    pub version: u8,
    pub format: u8,
    pub method: u8,
    pub filter: u8,
    pub filter_cto: u8,
    pub compressed: Span,
    pub decoded_size: u32,
    pub original_file_size: u32,
    pub compressed_adler32: u32,
    pub decoded_adler32: u32,
    #[serde(skip)]
    pub(crate) damaged_signature: Option<[u8; 4]>,
}

pub(crate) fn probe(input: &mut File, section: Span, kind: Kind) -> Result<UpxHeader, Problem> {
    let expected_format = match kind {
        Kind::Pe {
            machine: 0x14c,
            magic: 0x10b,
        } => 9,
        Kind::Pe {
            machine: 0x8664,
            magic: 0x20b,
        } => 36,
        _ => return Err(Problem::Unsupported("native UPX PE format".into())),
    };
    let start = section.offset.saturating_sub(64);
    let end = section.offset + section.length;
    let mut buffer = [0; 1024];
    let probe_size = (end - start).min(buffer.len() as u64) as usize;
    read_at(input, start, &mut buffer[..probe_size])?;
    let mut repaired = None;
    let mut ambiguous = false;
    for (relative, raw) in buffer[..probe_size].windows(HEADER_SIZE).enumerate() {
        let signature: [u8; 4] = raw[..4].try_into().unwrap();
        let intact = &signature == b"UPX!";
        if !intact && !(10..=14).contains(&raw[4]) {
            continue;
        }
        let checksum = raw[4..31].iter().map(|&byte| u32::from(byte)).sum::<u32>() % 251;
        if !(10..255).contains(&raw[4])
            || raw[5] != expected_format
            || checksum != u32::from(raw[31])
        {
            continue;
        }
        let offset = start + relative as u64;
        let compressed = Span {
            offset: offset + HEADER_SIZE as u64,
            length: u64::from(le32(raw, 20)),
        };
        let decoded_size = le32(raw, 16);
        if compressed.offset < section.offset
            || compressed.offset > end
            || compressed.length < 2
            || compressed.length > end - compressed.offset
            || compressed.length > u64::from(decoded_size)
        {
            continue;
        }
        let header = UpxHeader {
            offset,
            version: raw[4],
            format: raw[5],
            method: raw[6],
            filter: raw[28],
            filter_cto: raw[29],
            compressed,
            decoded_size,
            original_file_size: le32(raw, 24),
            compressed_adler32: le32(raw, 12),
            decoded_adler32: le32(raw, 8),
            damaged_signature: (!intact).then_some(signature),
        };
        if intact {
            return Ok(header);
        }
        ambiguous |= repaired.replace(header).is_some();
    }
    if ambiguous {
        return Err(invalid("ambiguous UPX signature recovery"));
    }
    repaired.ok_or_else(|| invalid("no checksum-valid UPX block header in the UPX1 section range"))
}

const BLOCK_LIMIT: u64 = 64 * 1024 * 1024;

#[derive(Debug, Serialize)]
pub struct UpxPayload {
    pub method: &'static str,
    pub base_rva: u32,
    pub entry_rva: u32,
    pub pe_metadata_offset: usize,
    pub sections: Vec<UpxPeSection>,
}

#[derive(Debug, Serialize)]
pub struct UpxPeSection {
    pub name: String,
    pub rva: u32,
    pub virtual_size: u32,
    pub raw_size: u32,
    pub original_file_offset: u32,
    pub decoded_offset: u32,
}

pub(crate) struct Recovered {
    pub bytes: Vec<u8>,
    pub span: Span,
    pub payload: UpxPayload,
}

pub(crate) fn recover(
    input: &mut File,
    layout: PackedPe,
    kind: Kind,
    header: Option<&UpxHeader>,
    budget: &mut Budget,
) -> Result<Recovered, Problem> {
    budget.check_time()?;
    let (span, bytes, payload) = if let Some(header) = header {
        let method = Method::from_code(header.method)
            .ok_or_else(|| Problem::Unsupported(format!("native UPX method {}", header.method)))?;
        let limit = u64::from(header.decoded_size);
        if limit > budget.output_left {
            return Err(Problem::Limited("decompressed byte budget"));
        }
        if limit > BLOCK_LIMIT {
            return Err(Problem::Limited("native UPX decoded block size"));
        }
        let compressed = read_block(input, header.compressed, budget)?;
        if adler2::adler32_slice(&compressed) != header.compressed_adler32 {
            return Err(invalid("UPX compressed Adler-32 mismatch"));
        }
        let (bytes, consumed) = nrv::decode(&compressed, method, limit as usize, budget)?;
        if bytes.len() as u64 != limit
            || consumed != compressed.len()
            || adler2::adler32_slice(&bytes) != header.decoded_adler32
        {
            return Err(invalid("UPX decoded size or Adler-32 mismatch"));
        }
        let payload = pe_payload(&bytes, layout, kind, method.name)?;
        (header.compressed, bytes, payload)
    } else {
        recover_from_stub(input, layout, kind, budget)?
    };

    Ok(Recovered {
        bytes,
        span,
        payload,
    })
}

fn recover_from_stub(
    input: &mut File,
    layout: PackedPe,
    kind: Kind,
    budget: &mut Budget,
) -> Result<(Span, Vec<u8>, UpxPayload), Problem> {
    if !matches!(
        kind,
        Kind::Pe {
            machine: 0x8664,
            magic: 0x20b
        }
    ) {
        return Err(Problem::Unsupported(
            "native UPX recovery without a header requires AMD64 PE".into(),
        ));
    }
    let compressed = stub_range(input, layout)?;
    let bytes = read_block(input, compressed, budget)?;
    let mut limited = None;
    for code in [2, 5, 8] {
        budget.charge_candidate()?;
        let method = Method::from_code(code).unwrap();
        match nrv::decode(&bytes, method, BLOCK_LIMIT as usize, budget) {
            Ok((decoded, consumed)) => {
                let padding = &bytes[consumed..];
                if padding.len() > 15 || padding.iter().any(|&byte| byte != 0) {
                    continue;
                }
                if let Ok(payload) = pe_payload(&decoded, layout, kind, method.name) {
                    let span = Span {
                        offset: compressed.offset,
                        length: consumed as u64,
                    };
                    return Ok((span, decoded, payload));
                }
            }
            Err(problem @ Problem::Limited(_)) => limited = Some(problem),
            Err(Problem::Invalid(_)) => {}
            Err(error) => return Err(error),
        }
    }
    Err(limited
        .unwrap_or_else(|| invalid("no structurally valid NRV block recovered from the UPX stub")))
}

fn stub_range(input: &mut File, layout: PackedPe) -> Result<Span, Problem> {
    let entry = layout
        .entry_rva
        .checked_sub(layout.source_rva)
        .map(u64::from)
        .filter(|&offset| offset + 14 <= layout.data.length)
        .ok_or_else(|| invalid("UPX entry point is outside the packed section"))?;
    let mut code = [0; 64];
    let count = (layout.data.length - entry).min(code.len() as u64) as usize;
    read_at(input, layout.data.offset + entry, &mut code[..count])?;
    for (delta, pair) in code[..count].windows(14).enumerate() {
        if pair[..3] != [0x48, 0x8d, 0x35] || pair[7..10] != [0x48, 0x8d, 0xbe] {
            continue;
        }
        let source =
            i64::from(layout.entry_rva) + delta as i64 + 7 + i64::from(le32(pair, 3) as i32);
        let target = source + i64::from(le32(pair, 10) as i32);
        if target != i64::from(layout.target_rva) {
            continue;
        }
        let relative = source - i64::from(layout.source_rva);
        if let Ok(start) = u64::try_from(relative)
            && start < entry
        {
            return Ok(Span {
                offset: layout.data.offset + start,
                length: entry - start,
            });
        }
    }
    Err(invalid(
        "standard UPX AMD64 source and destination pointers were not found",
    ))
}

fn read_block(input: &mut File, span: Span, budget: &mut Budget) -> Result<Vec<u8>, Problem> {
    if span.length > budget.decoder_left {
        return Err(Problem::Limited("decoder input byte budget"));
    }
    if span.length > BLOCK_LIMIT {
        return Err(Problem::Limited("native UPX compressed block size"));
    }
    let mut data = vec![0; span.length as usize];
    for (index, block) in data.chunks_mut(64 * 1024).enumerate() {
        budget.check_time()?;
        read_at(input, span.offset + index as u64 * 64 * 1024, block)?;
        budget.decoder_left -= block.len() as u64;
    }
    Ok(data)
}

fn pe_payload(
    bytes: &[u8],
    layout: PackedPe,
    kind: Kind,
    method: &'static str,
) -> Result<UpxPayload, Problem> {
    let Kind::Pe { machine, magic } = kind else {
        return Err(invalid("expected PE metadata"));
    };
    let end = bytes
        .len()
        .checked_sub(4)
        .ok_or_else(|| invalid("missing UPX PE metadata pointer"))?;
    let offset = le32(bytes, end) as usize;
    let metadata = bytes
        .get(offset..end)
        .filter(|data| data.len() >= 24)
        .ok_or_else(|| invalid("UPX PE metadata pointer is out of bounds"))?;
    if &metadata[..4] != b"PE\0\0" || le16(metadata, 4) != machine {
        return Err(invalid("UPX PE metadata signature or machine mismatch"));
    }
    let section_count = le16(metadata, 6);
    let optional_size = usize::from(le16(metadata, 20));
    let minimum = if magic == 0x20b { 112 } else { 96 };
    if !(1..=96).contains(&section_count)
        || optional_size < minimum
        || metadata.len() < 24 + optional_size + usize::from(section_count) * 40
        || le16(metadata, 24) != magic
    {
        return Err(invalid("invalid UPX PE metadata or section table"));
    }
    let entry_rva = le32(metadata, 24 + 16);
    let base_rva = layout.target_rva;
    let image_size = le32(metadata, 24 + 56);
    let table = &metadata[24 + optional_size..][..usize::from(section_count) * 40];
    let mut backed_entry = false;
    let mut sections = Vec::with_capacity(usize::from(section_count));
    for (index, section) in table.as_chunks::<40>().0.iter().enumerate() {
        let rva = le32(section, 12);
        let raw_size = le32(section, 16);
        let virtual_size = le32(section, 8).max(raw_size);
        if (index == 0 && rva != base_rva)
            || rva < base_rva
            || rva >= image_size
            || rva
                .checked_add(virtual_size)
                .is_none_or(|end| end > image_size)
        {
            return Err(invalid("invalid recovered UPX PE virtual section range"));
        }
        let executable = le32(section, 36) & 0x2000_0000 != 0;
        if executable && entry_rva >= rva && entry_rva - rva < raw_size {
            backed_entry = ((entry_rva - base_rva) as usize) < offset;
        }
        let name_end = memchr::memchr(0, &section[..8]).unwrap_or(8);
        sections.push(UpxPeSection {
            name: String::from_utf8_lossy(&section[..name_end]).into_owned(),
            rva,
            virtual_size: le32(section, 8),
            raw_size,
            original_file_offset: le32(section, 20),
            decoded_offset: rva - base_rva,
        });
    }
    let is_dll = le16(metadata, 22) & 0x2000 != 0;
    if !(backed_entry || entry_rva == 0 && is_dll) {
        return Err(invalid(
            "recovered PE entry point is not in decoded executable data",
        ));
    }

    Ok(UpxPayload {
        method,
        base_rva,
        entry_rva,
        pe_metadata_offset: offset,
        sections,
    })
}
