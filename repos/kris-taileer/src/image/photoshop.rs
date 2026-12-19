use flate2::{Decompress, FlushDecompress, Status};

use super::{Kind, Layout, Source, be32};
use crate::{Problem, invalid};

pub(super) const MAGIC: &[u8; 4] = b"8BPS";

pub(super) fn probe(source: &mut Source<'_>) -> Result<(Kind, Layout), Problem> {
    let header = source.bytes::<26>(0)?;
    let version = be16(&header, 4);
    let large = version == 2;
    let limit = if large { 300_000 } else { 30_000 };
    let channels = u64::from(be16(&header, 12));
    let height = be32(&header, 14);
    let width = be32(&header, 18);
    let depth = be16(&header, 22);
    if &header[..4] != MAGIC
        || !matches!(version, 1 | 2)
        || header[6..12] != [0; 6]
        || !(1..=56).contains(&channels)
        || !matches!(depth, 1 | 8 | 16 | 32)
        || !(1..=limit).contains(&height)
        || !(1..=limit).contains(&width)
        || !matches!(be16(&header, 24), 0..=4 | 7..=9)
    {
        return Err(invalid("invalid Photoshop document header"));
    }

    let color_length = u64::from(be32(&source.bytes::<4>(26)?, 0));
    let resource_start = source.end(30, color_length)?;
    let resource_length = u64::from(be32(&source.bytes::<4>(resource_start)?, 0));
    let resource_data = resource_start + 4;
    let layers = source.end(resource_data, resource_length)?;
    resources(source, resource_data, layers)?;
    let (length, length_width) = if large {
        (u64::from_be_bytes(source.bytes::<8>(layers)?), 8)
    } else {
        (u64::from(be32(&source.bytes::<4>(layers)?, 0)), 4)
    };
    let composite = source.end(layers + length_width, length)?;
    let method = be16(&source.bytes::<2>(composite)?, 0);
    let start = composite + 2;
    let rows = u64::from(height) * channels;
    let row_width = (u64::from(width) * u64::from(depth)).div_ceil(8);
    let raw_length = rows * row_width;
    let length = match method {
        0 => source.end(start, raw_length)?,
        1 => rle(source, start, rows, row_width, if large { 4 } else { 2 })?,
        2 | 3 => zlib(source, start, raw_length)?,
        _ => return Err(invalid("invalid Photoshop composite compression")),
    };
    Ok((
        if large { Kind::Psb } else { Kind::Psd },
        Layout {
            length,
            dimensions: Some((width, height)),
            evidence: "Photoshop header, resource lengths and composite image extent checked",
        },
    ))
}

fn resources(source: &mut Source<'_>, mut position: u64, end: u64) -> Result<(), Problem> {
    while position < end {
        source.budget.charge_entry()?;
        if end - position < 12 {
            return Err(invalid("incomplete Photoshop resource block"));
        }
        let header = source.bytes::<7>(position)?;
        if &header[..4] != b"8BIM" {
            return Err(invalid("invalid Photoshop resource signature"));
        }
        let name_length = (1 + u64::from(header[6])).next_multiple_of(2);
        let field = position + 6 + name_length;
        if field + 4 > end {
            return Err(invalid("Photoshop resource name outside the section"));
        }
        let length = u64::from(be32(&source.bytes::<4>(field)?, 0)).next_multiple_of(2);
        position = field + 4 + length;
        if position > end {
            return Err(invalid("Photoshop resource data outside the section"));
        }
    }
    Ok(())
}

fn rle(
    source: &mut Source<'_>,
    start: u64,
    rows: u64,
    width: u64,
    entry: u64,
) -> Result<u64, Problem> {
    let mut offset = source.end(start, rows * entry)?;
    let mut table = [0; 8192];
    let mut row = Vec::new();
    let mut position = start;
    let end = offset;
    while position < end {
        let count = (end - position).min(table.len() as u64) as usize;
        source.read(position, &mut table[..count])?;
        for key in table[..count].chunks_exact(entry as usize) {
            let size = if entry == 2 {
                be16(key, 0).into()
            } else {
                be32(key, 0)
            };
            if size == 0 || u64::from(size) > 2 * width + 1024 {
                return Err(invalid("invalid Photoshop RLE scanline size"));
            }
            source.end(offset, u64::from(size))?;
            row.resize(size as usize, 0);
            source.read(offset, &mut row)?;
            validate_row(&row, width)?;
            offset += u64::from(size);
        }
        position += count as u64;
    }
    Ok(offset)
}

fn validate_row(mut row: &[u8], width: u64) -> Result<(), Problem> {
    let mut decoded = 0;
    while let Some((&control, rest)) = row.split_first() {
        let (consumed, output) = match control {
            0..=127 => (usize::from(control) + 1, u64::from(control) + 1),
            128 => (0, 0),
            _ => (1, 257 - u64::from(control)),
        };
        row = rest
            .get(consumed..)
            .ok_or_else(|| invalid("truncated Photoshop RLE command"))?;
        decoded += output;
        if decoded > width {
            return Err(invalid("Photoshop RLE row exceeds its decoded width"));
        }
    }
    if decoded != width {
        return Err(invalid("Photoshop RLE row has the wrong decoded width"));
    }
    Ok(())
}

fn zlib(source: &mut Source<'_>, start: u64, expected: u64) -> Result<u64, Problem> {
    if expected > source.budget.output_left {
        return Err(Problem::Limited("Photoshop decoded composite size"));
    }
    let mut decoder = Decompress::new(true);
    let mut buffer = [0; 32768];
    let mut output = [0; 32768];
    let mut position = start;
    loop {
        let count = (source.len - position)
            .min(buffer.len() as u64)
            .min(source.budget.decoder_left) as usize;
        if count == 0 {
            return if position == source.len {
                Err(invalid("truncated Photoshop zlib composite"))
            } else {
                Err(Problem::Limited("decoder input byte budget"))
            };
        }
        source.read(position, &mut buffer[..count])?;
        let mut input = &buffer[..count];
        loop {
            source.budget.check_time()?;
            let before = (decoder.total_in(), decoder.total_out());
            let status = decoder
                .decompress(input, &mut output, FlushDecompress::None)
                .map_err(|_| invalid("invalid Photoshop zlib composite"))?;
            let consumed = decoder.total_in() - before.0;
            let written = decoder.total_out() - before.1;
            if decoder.total_out() > expected {
                return Err(invalid("Photoshop zlib composite exceeds its decoded size"));
            }
            if status == Status::StreamEnd {
                return if decoder.total_out() == expected {
                    Ok(start + decoder.total_in())
                } else {
                    Err(invalid(
                        "Photoshop zlib composite has the wrong decoded size",
                    ))
                };
            }
            input = &input[consumed as usize..];
            if input.is_empty() && written < output.len() as u64 {
                break;
            }
            if consumed == 0 && written == 0 {
                return Err(invalid("stalled Photoshop zlib decoder"));
            }
        }
        position += count as u64;
    }
}

fn be16(bytes: &[u8], offset: usize) -> u16 {
    u16::from_be_bytes(bytes[offset..offset + 2].try_into().unwrap())
}
