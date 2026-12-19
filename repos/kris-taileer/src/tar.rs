use std::fs::File;

use crate::{Budget, Problem, Span, invalid, read_at};

pub(crate) const MAGIC: &[u8; 5] = b"ustar";
pub(crate) const MAGIC_OFFSET: u64 = 257;
const BLOCK: u64 = 512;

pub(crate) struct Archive {
    pub span: Span,
    pub entries: Vec<Entry>,
    pub extended: bool,
}

pub(crate) struct Entry {
    pub name: String,
    pub offset: u64,
    pub data: Span,
    pub kind: u8,
}

impl Archive {
    pub fn probe(
        input: &mut File,
        size: u64,
        offset: u64,
        budget: &mut Budget,
    ) -> Result<Self, Problem> {
        let mut entries = Vec::new();
        let mut next = offset;
        let mut header = [0; BLOCK as usize];
        let mut extended = false;
        let mut pending = false;
        let mut pax_length = None;
        loop {
            budget.check_time()?;
            read_block(input, size, next, &mut header, budget)?;
            let mut data = next + BLOCK;
            if header.iter().all(|&byte| byte == 0) {
                read_block(input, size, data, &mut header, budget)?;
                if entries.is_empty() || pending || header.iter().any(|&byte| byte != 0) {
                    return Err(invalid("invalid TAR end records"));
                }
                return Ok(Self {
                    span: Span {
                        offset,
                        length: data + BLOCK - offset,
                    },
                    entries,
                    extended,
                });
            }
            let gnu = match &header[257..265] {
                b"ustar\x0000" => false,
                b"ustar  \0" => true,
                _ => return Err(invalid("invalid TAR header signature or version")),
            };
            let checksum = header[..148]
                .iter()
                .chain(&header[156..])
                .map(|&byte| u64::from(byte))
                .sum::<u64>()
                + 8 * 32;
            if octal(&header[148..156]) != Some(checksum) {
                return Err(invalid("TAR header checksum mismatch"));
            }
            budget.charge_entry()?;
            let mut length = member_size(&header[124..136], gnu)
                .ok_or_else(|| invalid("invalid TAR member size"))?;
            let kind = header[156];
            match kind {
                b'x' | b'g' => {
                    extended = true;
                    let size = pax_size(input, data, length, size, budget)?;
                    if kind == b'x' {
                        pending = true;
                        if let Some(size) = size {
                            pax_length = size;
                        }
                    } else if size.is_some() {
                        return Err(Problem::Unsupported("global PAX size override".into()));
                    }
                }
                b'L' | b'K' => {
                    extended = true;
                    pending = true;
                }
                _ => {
                    pending = false;
                    length = pax_length.take().unwrap_or(length);
                    if kind == b'S' {
                        if !gnu {
                            return Err(invalid("GNU sparse member in a non-GNU TAR header"));
                        }
                        extended = true;
                        data = sparse_data(input, size, data, header[482], budget)?;
                    }
                }
            }
            let name = field(&header[..100]);
            if name.is_empty() {
                return Err(invalid("empty TAR member name"));
            }
            let prefix = if gnu { b"" } else { field(&header[345..500]) };
            let name = if prefix.is_empty() {
                String::from_utf8_lossy(name).into_owned()
            } else {
                format!(
                    "{}/{}",
                    String::from_utf8_lossy(prefix),
                    String::from_utf8_lossy(name)
                )
            };
            entries.push(Entry {
                name,
                offset: next,
                data: Span {
                    offset: data,
                    length,
                },
                kind,
            });
            next = length
                .div_ceil(BLOCK)
                .checked_mul(BLOCK)
                .and_then(|length| data.checked_add(length))
                .filter(|&end| end <= size)
                .ok_or_else(|| invalid("TAR member extends beyond input"))?;
        }
    }
}

fn pax_size(
    input: &mut File,
    offset: u64,
    length: u64,
    file_size: u64,
    budget: &mut Budget,
) -> Result<Option<Option<u64>>, Problem> {
    if length > file_size - offset {
        return Err(invalid("truncated PAX extended header"));
    }
    if length > 1024 * 1024 {
        return Err(Problem::Limited("PAX extended header size"));
    }
    budget.decoder_left = budget
        .decoder_left
        .checked_sub(length)
        .ok_or(Problem::Limited("decoder input byte budget"))?;
    let mut bytes = vec![0; length as usize];
    read_at(input, offset, &mut bytes)?;
    let mut records = bytes.as_slice();
    let mut size = None;
    while !records.is_empty() {
        budget.check_time()?;
        let separator = records
            .iter()
            .take(12)
            .position(|&byte| byte == b' ')
            .ok_or_else(|| invalid("invalid PAX record length"))?;
        let record_length = decimal(&records[..separator])
            .filter(|&value| value <= records.len() as u64 && value > (separator + 2) as u64)
            .ok_or_else(|| invalid("invalid PAX record length"))?
            as usize;
        let record = records[separator + 1..record_length]
            .strip_suffix(b"\n")
            .ok_or_else(|| invalid("missing PAX record terminator"))?;
        let assignment = memchr::memchr(b'=', record)
            .filter(|&pos| pos > 0)
            .ok_or_else(|| invalid("invalid PAX record assignment"))?;
        if &record[..assignment] == b"size" {
            let value = &record[assignment + 1..];
            size = Some(if value.is_empty() {
                None
            } else {
                Some(decimal(value).ok_or_else(|| invalid("invalid PAX size override"))?)
            });
        }
        records = &records[record_length..];
    }
    Ok(size)
}

fn decimal(bytes: &[u8]) -> Option<u64> {
    if bytes.is_empty() || !bytes.iter().all(u8::is_ascii_digit) {
        return None;
    }
    std::str::from_utf8(bytes).ok()?.parse().ok()
}

fn sparse_data(
    input: &mut File,
    size: u64,
    mut offset: u64,
    mut extension: u8,
    budget: &mut Budget,
) -> Result<u64, Problem> {
    let mut block = [0; BLOCK as usize];
    while extension != 0 {
        if !matches!(extension, 1 | b'1') {
            return Err(invalid("invalid GNU sparse extension flag"));
        }
        budget.check_time()?;
        budget.charge_entry()?;
        read_block(input, size, offset, &mut block, budget)?;
        extension = block[504];
        offset += BLOCK;
    }
    Ok(offset)
}

fn read_block(
    input: &mut File,
    size: u64,
    offset: u64,
    header: &mut [u8],
    budget: &mut Budget,
) -> Result<(), Problem> {
    if size - offset < BLOCK {
        return Err(invalid("truncated TAR header or end records"));
    }
    budget.decoder_left = budget
        .decoder_left
        .checked_sub(BLOCK)
        .ok_or(Problem::Limited("decoder input byte budget"))?;
    read_at(input, offset, header)?;
    Ok(())
}

fn field(bytes: &[u8]) -> &[u8] {
    &bytes[..memchr::memchr(0, bytes).unwrap_or(bytes.len())]
}

fn octal(bytes: &[u8]) -> Option<u64> {
    let value = std::str::from_utf8(bytes).ok()?.trim_matches(['\0', ' ']);
    if value.bytes().any(|byte| !matches!(byte, b'0'..=b'7')) {
        return None;
    }
    u64::from_str_radix(value, 8).ok()
}

fn member_size(bytes: &[u8], gnu: bool) -> Option<u64> {
    if gnu && bytes[0] == 0x80 {
        return bytes[1..].iter().try_fold(0u64, |size, &byte| {
            size.checked_mul(256)?.checked_add(u64::from(byte))
        });
    }
    octal(bytes)
}
