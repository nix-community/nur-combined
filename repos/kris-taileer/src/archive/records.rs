use super::{Kind, Source};
use crate::{Problem, invalid, le16, le32};

pub(crate) const AR: &[u8] = b"!<arch>\n";
pub(crate) const NEWC: &[u8] = b"070701";
pub(crate) const CPIO_CRC: &[u8] = b"070702";
pub(crate) const CPIO_HEADER_LEN: usize = 110;
pub(crate) const CAB: &[u8] = b"MSCF";

pub(super) fn cab(source: &mut Source<'_>) -> Result<u64, Problem> {
    let header = source.read::<36>(0)?;
    let length = u64::from(le32(&header, 8));
    let files = u64::from(le32(&header, 16));
    let folders = u64::from(le16(&header, 26));
    let count = u64::from(le16(&header, 28));
    let flags = le16(&header, 30);
    if &header[..4] != CAB
        || le32(&header, 4) != 0
        || le32(&header, 12) != 0
        || le32(&header, 20) != 0
        || header[24..26] != [3, 1]
        || count == 0
        || folders == 0
        || flags & !7 != 0
        || files < 36 + 8 * folders
        || files + 17 * count > length
    {
        return Err(invalid("invalid Cabinet header or table bounds"));
    }
    if flags & 3 != 0 {
        return Err(Problem::Unsupported("multi-volume Cabinet".into()));
    }
    source.end(0, length)
}

pub(super) fn ar(source: &mut Source<'_>) -> Result<(Kind, u64), Problem> {
    source.end(0, AR.len() as u64)?;
    let mut next = AR.len() as u64;
    let mut count = 0;
    let mut debian_version = false;
    let mut control = false;
    let mut data = false;
    while source.length - next >= 60 {
        let header = source.read::<60>(next)?;
        if &header[58..] != b"`\n" {
            break;
        }
        source.budget.charge_entry()?;
        let size = number(header[48..58].trim_ascii(), 10)
            .ok_or_else(|| invalid("invalid AR member size"))?;
        let name = header[..16].trim_ascii_end();
        if name.is_empty() {
            return Err(invalid("empty AR member name"));
        }
        let name = name.strip_suffix(b"/").unwrap_or(name);
        let start = next + 60;
        let end = source.end(start, size)?;
        if count == 0 && name == b"debian-binary" && size == 4 {
            debian_version = source.read::<4>(start)? == *b"2.0\n";
        } else if debian_version {
            control |= name == b"control.tar" || name.starts_with(b"control.tar.");
            data |= name == b"data.tar" || name.starts_with(b"data.tar.");
        }
        next = if size % 2 == 0 {
            end
        } else {
            if source.read::<1>(end)? != *b"\n" {
                return Err(invalid("invalid AR member padding"));
            }
            end + 1
        };
        count += 1;
    }
    if count == 0 {
        return Err(invalid("no complete AR member headers"));
    }
    let kind = if debian_version && control && data {
        Kind::Deb
    } else {
        Kind::Ar
    };
    Ok((kind, next))
}

pub(super) fn cpio(source: &mut Source<'_>) -> Result<u64, Problem> {
    let mut next = 0;
    loop {
        let header = source.read::<CPIO_HEADER_LEN>(next)?;
        let verify_checksum = match &header[..6] {
            magic if magic == NEWC => false,
            magic if magic == CPIO_CRC => true,
            _ => return Err(invalid("invalid CPIO newc header")),
        };
        source.budget.charge_entry()?;
        let mut fields = [0; 13];
        for (value, raw) in fields.iter_mut().zip(header[6..].as_chunks::<8>().0) {
            *value = number(raw, 16).ok_or_else(|| invalid("invalid CPIO hexadecimal field"))?;
        }
        let [_, _, _, _, _, _, size, _, _, _, _, name_len, checksum] = fields;
        if !(1..=4096).contains(&name_len) {
            return Err(invalid("invalid CPIO filename length"));
        }
        let name_offset = next + CPIO_HEADER_LEN as u64;
        let mut name = vec![0; name_len as usize];
        source.fill(name_offset, &mut name)?;
        let Some(nul) = memchr::memchr(0, &name) else {
            return Err(invalid("unterminated CPIO filename"));
        };
        if nul == 0 || name[nul..].iter().any(|&byte| byte != 0) {
            return Err(invalid("invalid CPIO filename"));
        }
        let data = align(source.end(name_offset, name_len)?)?;
        let end = source.end(data, size)?;
        next = align(end)?;
        source.end(next, 0)?;
        if verify_checksum {
            if sum(source, data, end)? != checksum as u32 {
                return Err(invalid("CPIO data checksum mismatch"));
            }
        } else if checksum != 0 {
            return Err(invalid("unexpected CPIO newc checksum"));
        }
        if &name[..nul] == b"TRAILER!!!" {
            return if size == 0 {
                Ok(next)
            } else {
                Err(invalid("invalid CPIO trailer size"))
            };
        }
        if next == source.length {
            return Ok(next);
        }
    }
}

fn number(bytes: &[u8], radix: u32) -> Option<u64> {
    if bytes.is_empty()
        || !bytes.iter().all(|byte| match radix {
            10 => byte.is_ascii_digit(),
            _ => byte.is_ascii_hexdigit(),
        })
    {
        return None;
    }
    u64::from_str_radix(std::str::from_utf8(bytes).ok()?, radix).ok()
}

fn align(offset: u64) -> Result<u64, Problem> {
    offset
        .checked_next_multiple_of(4)
        .ok_or_else(|| invalid("CPIO alignment overflow"))
}

fn sum(source: &mut Source<'_>, mut offset: u64, end: u64) -> Result<u32, Problem> {
    let mut buffer = [0; 8192];
    let mut checksum = 0u32;
    while offset < end {
        let length = (end - offset).min(buffer.len() as u64) as usize;
        source.fill(offset, &mut buffer[..length])?;
        checksum = buffer[..length]
            .iter()
            .fold(checksum, |acc, &byte| acc.wrapping_add(u32::from(byte)));
        offset += length as u64;
    }
    Ok(checksum)
}
