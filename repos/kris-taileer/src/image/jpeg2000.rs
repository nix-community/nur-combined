use super::{Layout, Source, be32};
use crate::{Problem, invalid};

pub(super) const JP2: &[u8; 12] = b"\x00\x00\x00\x0cjP  \x0d\x0a\x87\x0a";
pub(super) const CODESTREAM: &[u8; 4] = b"\xff\x4f\xff\x51";

pub(super) fn codestream(source: &mut Source<'_>) -> Result<Layout, Problem> {
    let (length, dimensions) = stream(source, 0, source.len)?;
    Ok(Layout {
        length,
        dimensions: Some(dimensions),
        evidence: "JPEG 2000 image geometry, tile-part ranges and end marker checked",
    })
}

pub(super) fn boxed(source: &mut Source<'_>) -> Result<Layout, Problem> {
    if &source.bytes::<12>(0)? != JP2 {
        return Err(invalid("invalid JP2 signature"));
    }
    let mut offset = 12;
    let mut dimensions = None;
    let mut checked_stream = false;
    let mut brand = false;
    while source.len - offset >= 8 {
        source.budget.charge_entry()?;
        let header = source.bytes::<8>(offset)?;
        let kind = &header[4..];
        if offset == 12 && kind != b"ftyp" {
            return Err(invalid("JP2 file type box missing"));
        }
        if !matches!(
            kind,
            b"ftyp" | b"jp2h" | b"jp2c" | b"jp2i" | b"xml " | b"uuid" | b"uinf" | b"free"
        ) {
            break;
        }
        let declared = be32(&header, 0);
        let (length, header) = match declared {
            0 if kind == b"jp2c" => (source.len - offset, 8),
            0 => {
                return Err(Problem::Unsupported(
                    "open-ended non-codestream JP2 box".into(),
                ));
            }
            1 => (u64::from_be_bytes(source.bytes::<8>(offset + 8)?), 16),
            size => (u64::from(size), 8),
        };
        if length < header {
            return Err(invalid("invalid JP2 box size"));
        }
        let end = source.end(offset, length)?;
        let data = offset + header;
        match kind {
            b"ftyp" if !brand && length >= header + 12 => {
                let file_type = source.bytes::<4>(data)?;
                if &file_type != b"jp2 " {
                    return Err(Problem::Unsupported(
                        "JPEG 2000 wrapper other than baseline JP2".into(),
                    ));
                }
                brand = true;
            }
            b"jp2h" if dimensions.is_none() && length >= header + 22 => {
                let fields = source.bytes::<22>(data)?;
                if &fields[4..8] != b"ihdr"
                    || be32(&fields, 0) != 22
                    || be32(&fields, 8) == 0
                    || be32(&fields, 12) == 0
                {
                    return Err(invalid("invalid JP2 image header"));
                }
                dimensions = Some((be32(&fields, 12), be32(&fields, 8)));
            }
            b"jp2c" if !checked_stream => {
                let (stream_end, actual) = stream(source, data, end)?;
                if dimensions != Some(actual) || declared != 0 && stream_end != end {
                    return Err(invalid("JP2 box disagrees with its codestream"));
                }
                checked_stream = true;
                if declared == 0 {
                    offset = stream_end;
                    break;
                }
            }
            b"ftyp" | b"jp2h" | b"jp2c" => {
                return Err(invalid("invalid or repeated mandatory JP2 box"));
            }
            _ => (),
        }
        offset = end;
    }
    if !checked_stream {
        return Err(invalid("JP2 codestream missing"));
    }
    Ok(Layout {
        length: offset,
        dimensions,
        evidence: "JP2 box bounds and matching JPEG 2000 codestream checked",
    })
}

fn stream(source: &mut Source<'_>, offset: u64, limit: u64) -> Result<(u64, (u32, u32)), Problem> {
    if limit.saturating_sub(offset) < 42 {
        return Err(invalid("truncated JPEG 2000 image geometry"));
    }
    let header = source.bytes::<42>(offset)?;
    if &header[..4] != CODESTREAM {
        return Err(invalid("missing JPEG 2000 start or SIZ marker"));
    }
    let size = u64::from(u16::from_be_bytes(header[4..6].try_into().unwrap()));
    let components = u64::from(u16::from_be_bytes(header[40..42].try_into().unwrap()));
    let (width, height) = (
        be32(&header, 8).checked_sub(be32(&header, 16)),
        be32(&header, 12).checked_sub(be32(&header, 20)),
    );
    let (Some(width @ 1..), Some(height @ 1..)) = (width, height) else {
        return Err(invalid("invalid JPEG 2000 dimensions"));
    };
    if components == 0
        || size != 38 + 3 * components
        || be32(&header, 24) == 0
        || be32(&header, 28) == 0
    {
        return Err(invalid("invalid JPEG 2000 component or tile geometry"));
    }
    let mut position = forward(offset, 4 + size, limit)?;
    let mut tiling = false;
    while position < limit {
        source.budget.charge_entry()?;
        match marker(source, position, limit)? {
            0xff90 => {
                tiling = true;
                let start = position;
                forward(start, 12, limit)?;
                let tile = source.bytes::<12>(start)?;
                if tile[2..4] != [0, 10] {
                    return Err(invalid("invalid JPEG 2000 tile-part header"));
                }
                let length = u64::from(be32(&tile, 6));
                if length != 0 && length < 14 {
                    return Err(invalid("invalid JPEG 2000 tile-part length"));
                }
                let end = if length == 0 {
                    limit
                } else {
                    forward(start, length, limit)?
                };
                position += 12;
                while marker(source, position, end)? != 0xff93 {
                    source.budget.charge_entry()?;
                    position = segment(source, position, end)?;
                }
                position = if length == 0 {
                    scan_end_marker(source, position + 2, limit)?
                } else {
                    end
                };
            }
            0xffd9 if tiling => return Ok((position + 2, (width, height))),
            _ if !tiling => position = segment(source, position, limit)?,
            _ => return Err(invalid("expected JPEG 2000 tile-part or end marker")),
        }
    }
    Err(invalid("JPEG 2000 end marker missing"))
}

fn marker(source: &mut Source<'_>, offset: u64, limit: u64) -> Result<u16, Problem> {
    forward(offset, 2, limit)?;
    let marker = u16::from_be_bytes(source.bytes::<2>(offset)?);
    if !(0xff01..=0xfffe).contains(&marker) {
        return Err(invalid("invalid JPEG 2000 marker"));
    }
    Ok(marker)
}

fn segment(source: &mut Source<'_>, offset: u64, limit: u64) -> Result<u64, Problem> {
    let kind = marker(source, offset, limit)?;
    if matches!(kind, 0xff4f | 0xff51 | 0xff90 | 0xff93 | 0xffd9) {
        return Err(invalid("unexpected JPEG 2000 marker within a header"));
    }
    if kind == 0xff92 || (0xff30..=0xff3f).contains(&kind) {
        return forward(offset, 2, limit);
    }
    forward(offset, 4, limit)?;
    let length = u64::from(u16::from_be_bytes(source.bytes::<2>(offset + 2)?));
    if length < 2 {
        return Err(invalid("invalid JPEG 2000 marker segment length"));
    }
    forward(offset, length + 2, limit)
}

fn scan_end_marker(source: &mut Source<'_>, mut offset: u64, limit: u64) -> Result<u64, Problem> {
    let mut buffer = [0; 32768];
    while limit - offset >= 2 {
        let size = (limit - offset).min(buffer.len() as u64) as usize;
        source.read(offset, &mut buffer[..size])?;
        if let Some(found) = memchr::memmem::find(&buffer[..size], b"\xff\xd9") {
            return Ok(offset + found as u64);
        }
        offset += size as u64 - 1;
    }
    Err(invalid(
        "JPEG 2000 end marker missing from open-ended tile-part",
    ))
}

fn forward(offset: u64, length: u64, limit: u64) -> Result<u64, Problem> {
    offset
        .checked_add(length)
        .filter(|&end| end <= limit)
        .ok_or_else(|| invalid("JPEG 2000 segment outside declared bounds"))
}
