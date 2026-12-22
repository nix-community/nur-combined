use std::fs::File;

use super::{Kind, Source, be32};
use crate::{Budget, Codec, Problem, Span, invalid};

pub(crate) struct Part {
    pub name: &'static str,
    pub span: Span,
    pub codec: Codec,
    pub extension: &'static str,
    pub thumbnail: bool,
}

pub(crate) fn parts(
    file: &mut File,
    span: Span,
    kind: Kind,
    budget: &mut Budget,
) -> Result<Vec<Part>, Problem> {
    let mut source = Source {
        input: file,
        offset: span.offset,
        len: span.length,
        budget,
    };
    match kind {
        Kind::Png => png_parts(&mut source),
        Kind::Jpeg => jpeg_parts(&mut source),
        _ => Ok(Vec::new()),
    }
}

fn jpeg_parts(source: &mut Source<'_>) -> Result<Vec<Part>, Problem> {
    let mut result = Vec::new();
    let mut pos = 2;
    loop {
        let [marker] = source.bytes::<1>(pos + 1)?;
        pos += 2;
        if marker == 0xff {
            pos -= 1;
            continue;
        }
        if matches!(marker, 0xda | 0xd9) {
            break;
        }
        let size = u64::from(u16::from_be_bytes(source.bytes::<2>(pos)?));
        if size < 2 {
            return Err(invalid("invalid JPEG metadata segment size"));
        }
        let end = source.end(pos, size)?;
        if marker == 0xfe && size > 2 {
            source.budget.charge_entry()?;
            result.push(part(
                source,
                pos + 2,
                end,
                "JPEG comment",
                Codec::Stored,
                "txt",
                false,
            ));
        }
        if marker == 0xe1
            && size >= 16
            && &source.bytes::<6>(pos + 2)? == b"Exif\0\0"
            && let Some(thumb) = exif_thumbnail(source, pos + 8, end)?
        {
            result.push(thumb);
        }
        pos = end;
    }
    Ok(result)
}

fn png_parts(source: &mut Source<'_>) -> Result<Vec<Part>, Problem> {
    let mut result = Vec::new();
    let mut pos = 8;
    while pos < source.len {
        let chunk = source.bytes::<8>(pos)?;
        let size = u64::from(be32(&chunk, 0));
        let kind = &chunk[4..];
        let start = pos + 8;
        let end = source.end(start, size)?;
        let part = match kind {
            b"eXIf" => exif_thumbnail(source, start, end)?,
            b"tEXt" | b"zTXt" | b"iTXt" | b"iCCP" => png_text(source, kind, start, end)?,
            b"acTL" | b"fcTL" | b"fdAT" => None,
            _ if kind[0].is_ascii_lowercase() && kind[1].is_ascii_lowercase() && size > 0 => {
                Some(part(
                    source,
                    start,
                    end,
                    "PNG private chunk",
                    Codec::Stored,
                    "bin",
                    false,
                ))
            }
            _ => None,
        };
        if let Some(part) = part {
            source.budget.charge_entry()?;
            result.push(part);
        }
        pos = end + 4;
    }
    Ok(result)
}

fn png_text(
    source: &mut Source<'_>,
    kind: &[u8],
    start: u64,
    end: u64,
) -> Result<Option<Part>, Problem> {
    let limit = (end - start).min(4096) as usize;
    let mut header = vec![0; limit];
    source.read(start, &mut header)?;
    let keyword = memchr::memchr(0, &header);
    let Some(keyword @ 1..=79) = keyword else {
        return Err(invalid("missing or invalid PNG metadata keyword"));
    };
    let compression_pos = keyword + 1;
    let (name, extension, offset, compressed) = if kind == b"tEXt" {
        ("PNG tEXt text", "txt", compression_pos, false)
    } else if kind == b"iTXt" {
        let flags = header
            .get(compression_pos..compression_pos + 2)
            .ok_or_else(|| invalid("truncated PNG international text flags"))?;
        if flags[0] > 1 || flags[1] != 0 {
            return Err(invalid("invalid PNG international text compression flags"));
        }
        let mut offset = compression_pos + 2;
        for _ in 0..2 {
            offset += memchr::memchr(0, &header[offset..])
                .ok_or(Problem::Limited("PNG international text metadata header"))?
                + 1;
        }
        ("PNG iTXt text", "txt", offset, flags[0] == 1)
    } else {
        if header.get(compression_pos) != Some(&0) {
            return Err(invalid("invalid PNG metadata compression method"));
        }
        let (name, extension) = if kind == b"iCCP" {
            ("PNG ICC profile", "icc")
        } else {
            ("PNG zTXt text", "txt")
        };
        (name, extension, compression_pos + 1, true)
    };
    let start = start + offset as u64;
    if start == end {
        return Ok(None);
    }
    Ok(Some(part(
        source,
        start,
        end,
        name,
        if compressed {
            Codec::Zlib
        } else {
            Codec::Stored
        },
        extension,
        false,
    )))
}

fn exif_thumbnail(source: &mut Source<'_>, start: u64, end: u64) -> Result<Option<Part>, Problem> {
    if end - start < 8 {
        return Err(invalid("truncated EXIF TIFF header"));
    }
    let header = source.bytes::<8>(start)?;
    let little = match &header[..4] {
        b"II*\0" => true,
        b"MM\0*" => false,
        _ => return Err(invalid("invalid EXIF TIFF header")),
    };
    let word = |value: &[u8]| {
        if little {
            u16::from_le_bytes(value[..2].try_into().unwrap())
        } else {
            u16::from_be_bytes(value[..2].try_into().unwrap())
        }
    };
    let long = |value: &[u8]| {
        if little {
            u32::from_le_bytes(value[..4].try_into().unwrap())
        } else {
            u32::from_be_bytes(value[..4].try_into().unwrap())
        }
    };
    let first = u64::from(long(&header[4..]));
    let (next, _) = ifd_range(source, start, end, first, word)?;
    let second = u64::from(long(&source.bytes::<4>(next)?));
    if second == 0 {
        return Ok(None);
    }
    if second == first {
        return Err(invalid("cyclic EXIF thumbnail directory"));
    }
    let (stop, count) = ifd_range(source, start, end, second, word)?;
    let mut offset = None;
    let mut length = None;
    for index in 0..count {
        source.budget.charge_entry()?;
        let entry = source.bytes::<12>(stop - 12 * (count - index))?;
        let value = match word(&entry) {
            0x201 => &mut offset,
            0x202 => &mut length,
            _ => continue,
        };
        if word(&entry[2..]) != 4 || long(&entry[4..]) != 1 || value.is_some() {
            return Err(invalid("invalid EXIF thumbnail offset or length field"));
        }
        *value = Some(u64::from(long(&entry[8..])));
    }
    match (offset, length) {
        (None, None) => Ok(None),
        (Some(offset), Some(length))
            if offset >= 8 && length > 0 && offset + length <= end - start =>
        {
            Ok(Some(part(
                source,
                start + offset,
                start + offset + length,
                "EXIF JPEG thumbnail",
                Codec::Stored,
                "jpg",
                true,
            )))
        }
        _ => Err(invalid("EXIF thumbnail outside its TIFF segment")),
    }
}

fn ifd_range(
    source: &mut Source<'_>,
    start: u64,
    end: u64,
    offset: u64,
    word: impl Fn(&[u8]) -> u16,
) -> Result<(u64, u64), Problem> {
    if offset < 8 || offset + 2 > end - start {
        return Err(invalid("EXIF TIFF directory outside the image segment"));
    }
    let count = u64::from(word(&source.bytes::<2>(start + offset)?));
    let stop = start + offset + 2 + count * 12;
    if stop + 4 > end {
        return Err(invalid("truncated EXIF TIFF directory"));
    }
    Ok((stop, count))
}

fn part(
    source: &Source<'_>,
    start: u64,
    end: u64,
    name: &'static str,
    codec: Codec,
    extension: &'static str,
    thumbnail: bool,
) -> Part {
    Part {
        name,
        span: Span {
            offset: source.offset + start,
            length: end - start,
        },
        codec,
        extension,
        thumbnail,
    }
}

pub(crate) struct IdatExtra {
    pub name: &'static str,
    pub bytes: Vec<u8>,
}

pub(crate) fn idat_extras(image: &[u8], budget: &mut Budget) -> Result<Vec<IdatExtra>, Problem> {
    const EXTRA_CAP: usize = 8 * 1024 * 1024;
    let header = image
        .get(16..29)
        .ok_or_else(|| invalid("truncated PNG IHDR"))?;
    let samples = match header[9] {
        0 | 3 => 1,
        2 => 3,
        4 => 2,
        6 => 4,
        _ => return Err(invalid("invalid PNG color type")),
    };
    let width = u64::from(be32(header, 0));
    let height = u64::from(be32(header, 4));
    let bits = samples * u64::from(header[8]);
    let expected = if header[12] == 0 {
        scanline_bytes(width, height, bits)
    } else {
        [
            (0, 0, 8, 8),
            (4, 0, 8, 8),
            (0, 4, 4, 8),
            (2, 0, 4, 4),
            (0, 2, 2, 4),
            (1, 0, 2, 2),
            (0, 1, 1, 2),
        ]
        .iter()
        .try_fold(0u64, |sum, &(x, y, dx, dy)| {
            let width = width.saturating_sub(x).div_ceil(dx);
            let height = height.saturating_sub(y).div_ceil(dy);
            sum.checked_add(scanline_bytes(width, height, bits)?)
        })
    }
    .filter(|&bytes| bytes <= 32 * 1024 * 1024)
    .ok_or(Problem::Limited(
        "PNG decoded scanline count for IDAT analysis",
    ))?;

    let mut idat = Vec::new();
    let mut pos = 8;
    while let Some(header) = image.get(pos..pos + 8) {
        budget.check_time()?;
        let size = be32(header, 0) as usize;
        let end = pos + 8 + size;
        if &header[4..] == b"IDAT" {
            let data = image
                .get(pos + 8..end)
                .ok_or_else(|| invalid("truncated PNG IDAT"))?;
            idat.extend_from_slice(data);
        }
        pos = end + 4;
    }

    let mut decoder = flate2::Decompress::new(true);
    let mut scratch = [0; 32768];
    let mut extra = Vec::new();
    let mut read = 0;
    loop {
        budget.check_time()?;
        let before = decoder.total_out();
        let result = decoder
            .decompress(&idat[read..], &mut scratch, flate2::FlushDecompress::None)
            .map_err(|error| invalid(error.to_string()))?;
        let consumed = decoder.total_in() as usize;
        let written = (decoder.total_out() - before) as usize;
        let start = expected.saturating_sub(before).min(written as u64) as usize;
        if extra.len() + written - start > EXTRA_CAP {
            return Err(Problem::Limited("PNG excess IDAT bytes"));
        }
        extra.extend_from_slice(&scratch[start..written]);
        if result == flate2::Status::StreamEnd {
            read = consumed;
            break;
        }
        if consumed == read && written == 0 {
            return Err(invalid("PNG IDAT stream lacks verified zlib end"));
        }
        read = consumed;
    }
    if decoder.total_out() < expected {
        return Err(invalid(
            "PNG IDAT stream is shorter than declared scanlines",
        ));
    }
    let mut findings = Vec::new();
    if extra.iter().any(|&byte| byte != 0) {
        findings.push(IdatExtra {
            name: "decoded data beyond PNG scanlines",
            bytes: extra,
        });
    }
    let tail = &idat[read..];
    if tail.iter().any(|&byte| byte != 0) {
        if tail.len() > EXTRA_CAP {
            return Err(Problem::Limited("PNG unused IDAT bytes"));
        }
        findings.push(IdatExtra {
            name: "bytes after PNG IDAT zlib stream",
            bytes: tail.to_vec(),
        });
    }
    Ok(findings)
}

fn scanline_bytes(width: u64, height: u64, bits: u64) -> Option<u64> {
    if width == 0 || height == 0 {
        return Some(0);
    }
    ((width * bits).div_ceil(8) + 1).checked_mul(height)
}
