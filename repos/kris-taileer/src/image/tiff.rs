use std::collections::HashSet;

use super::{Kind, Layout, Source};
use crate::{Problem, invalid};

pub(super) fn probe(source: &mut Source<'_>) -> Result<(Kind, Layout), Problem> {
    let header = source.bytes::<8>(0)?;
    let order = match &header[..2] {
        b"II" => Order::Little,
        b"MM" => Order::Big,
        _ => return Err(invalid("invalid TIFF byte order")),
    };
    let big = match order.u16(&header[2..]) {
        42 => false,
        43 if order.u16(&header[4..]) == 8 && order.u16(&header[6..]) == 0 => true,
        _ => return Err(invalid("invalid TIFF header")),
    };
    let (minimum, alignment, count_width, offset_width, entry_width, value_at, first) = if big {
        (16, 8, 8, 8, 20, 12, order.u64(&source.bytes::<8>(8)?))
    } else {
        (8, 2, 2, 4, 12, 8, u64::from(order.u32(&header[4..])))
    };
    let kind = if big { Kind::BigTiff } else { Kind::Tiff };
    let mut pending = vec![(first, true)];
    let mut seen = HashSet::new();
    let mut length = minimum;
    let mut dimensions = None;
    let mut dng = false;
    while let Some((offset, image_directory)) = pending.pop() {
        if offset < minimum || offset % alignment != 0 || !seen.insert(offset) {
            return Err(invalid("invalid, cyclic or repeated TIFF directory offset"));
        }
        source.budget.charge_entry()?;
        let count = if big {
            order.u64(&source.bytes::<8>(offset)?)
        } else {
            u64::from(order.u16(&source.bytes::<2>(offset)?))
        };
        if count > source.budget.entries_left as u64 {
            return Err(Problem::Limited("TIFF directory entry count budget"));
        }
        let entry_start = source.end(offset, count_width)?;
        let next_pos = source.end(entry_start, count * entry_width)?;
        length = length.max(source.end(next_pos, offset_width)?);
        let next = if big {
            order.u64(&source.bytes::<8>(next_pos)?)
        } else {
            u64::from(order.u32(&source.bytes::<4>(next_pos)?))
        };
        if next != 0 {
            pending.push((next, image_directory));
        }

        let mut width = None;
        let mut height = None;
        let mut strips = [None; 2];
        let mut tiles = [None; 2];
        let mut jpeg = [None; 2];
        for index in 0..count {
            source.budget.charge_entry()?;
            let pos = entry_start + entry_width * index;
            let mut field = [0; 20];
            source.read(pos, &mut field[..entry_width as usize])?;
            let tag = order.u16(&field[..2]);
            let kind = order.u16(&field[2..4]);
            let values = if big {
                order.u64(&field[4..])
            } else {
                u64::from(order.u32(&field[4..]))
            };
            let unit = match kind {
                1 | 2 | 6 | 7 => 1,
                3 | 8 => 2,
                4 | 9 | 11 | 13 => 4,
                5 | 10 | 12 => 8,
                16..=18 if big => 8,
                _ => return Err(Problem::Unsupported(format!("TIFF field type {kind}"))),
            };
            let bytes = values
                .checked_mul(unit)
                .ok_or_else(|| invalid("TIFF field byte count overflow"))?;
            let data = if bytes <= offset_width {
                pos + value_at as u64
            } else if big {
                order.u64(&field[value_at..])
            } else {
                u64::from(order.u32(&field[value_at..]))
            };
            if bytes > offset_width && data < minimum {
                return Err(invalid("invalid TIFF field value offset"));
            }
            length = length.max(source.end(data, bytes)?);
            let value = Field {
                kind,
                count: values,
                data,
            };
            match tag {
                256 => width = Some(value.scalar(source, order)?),
                257 => height = Some(value.scalar(source, order)?),
                273 => strips[0] = Some(value),
                279 => strips[1] = Some(value),
                324 => tiles[0] = Some(value),
                325 => tiles[1] = Some(value),
                513 => jpeg[0] = Some(value),
                50706 if offset == first && kind == 1 && values == 4 => {
                    dng = field[value_at] == 1;
                }
                514 => jpeg[1] = Some(value),
                330 | 34665 | 34853 | 40965 => {
                    if value.count > source.budget.entries_left as u64 {
                        return Err(Problem::Limited("TIFF directory count budget"));
                    }
                    source.budget.entries_left -= value.count as usize;
                    for index in 0..value.count {
                        let referenced = value.number(source, order, index)?;
                        if referenced != 0 {
                            pending.push((referenced, tag == 330));
                        }
                    }
                }
                _ => (),
            }
        }

        let mut found_data = false;
        for pair in [strips, tiles, jpeg] {
            let (offsets, sizes) = match pair {
                [Some(offsets), Some(sizes)]
                    if offsets.count == sizes.count && offsets.count > 0 =>
                {
                    (offsets, sizes)
                }
                [None, None] => continue,
                _ => return Err(invalid("TIFF data offsets and byte counts disagree")),
            };
            if offsets.count > source.budget.entries_left as u64 {
                return Err(Problem::Limited("TIFF data range count budget"));
            }
            source.budget.entries_left -= offsets.count as usize;
            for index in 0..offsets.count {
                let offset = offsets.number(source, order, index)?;
                let size = sizes.number(source, order, index)?;
                if (offset, size) == (0, 0) {
                    continue;
                }
                if offset < minimum || size == 0 {
                    return Err(invalid("invalid TIFF image data range"));
                }
                length = length.max(source.end(offset, size)?);
                found_data = true;
            }
        }

        if image_directory {
            let (Some(width), Some(height)) = (width, height) else {
                return Err(invalid("missing TIFF image dimensions"));
            };
            if width == 0 || height == 0 || !found_data {
                return Err(invalid("empty TIFF dimensions or image data"));
            }
            dimensions.get_or_insert((width, height));
        }
    }
    let kind = if dng { Kind::Dng } else { kind };
    let evidence = match kind {
        Kind::Dng => "DNG version tag and TIFF directory and data ranges checked",
        Kind::BigTiff => {
            "BigTIFF 64-bit directories and referenced image and metadata ranges checked"
        }
        _ => "classic TIFF directories and referenced image and metadata ranges checked",
    };
    Ok((
        kind,
        Layout {
            length,
            dimensions,
            evidence,
        },
    ))
}

#[derive(Clone, Copy)]
enum Order {
    Little,
    Big,
}

impl Order {
    fn u16(self, buffer: &[u8]) -> u16 {
        let word = buffer[..2].try_into().unwrap();
        match self {
            Self::Little => u16::from_le_bytes(word),
            Self::Big => u16::from_be_bytes(word),
        }
    }

    fn u32(self, buffer: &[u8]) -> u32 {
        let word = buffer[..4].try_into().unwrap();
        match self {
            Self::Little => u32::from_le_bytes(word),
            Self::Big => u32::from_be_bytes(word),
        }
    }
    fn u64(self, buffer: &[u8]) -> u64 {
        let word = buffer[..8].try_into().unwrap();
        match self {
            Self::Little => u64::from_le_bytes(word),
            Self::Big => u64::from_be_bytes(word),
        }
    }
}

#[derive(Clone, Copy)]
struct Field {
    kind: u16,
    count: u64,
    data: u64,
}

impl Field {
    fn scalar(self, source: &mut Source<'_>, order: Order) -> Result<u32, Problem> {
        if self.count != 1 {
            return Err(invalid("invalid TIFF field value count"));
        }
        u32::try_from(self.number(source, order, 0)?)
            .map_err(|_| invalid("TIFF image dimension exceeds supported bounds"))
    }

    fn number(self, source: &mut Source<'_>, order: Order, index: u64) -> Result<u64, Problem> {
        match self.kind {
            3 => Ok(u64::from(
                order.u16(&source.bytes::<2>(self.data + index * 2)?),
            )),
            4 | 13 => Ok(u64::from(
                order.u32(&source.bytes::<4>(self.data + index * 4)?),
            )),
            16 | 18 => Ok(order.u64(&source.bytes::<8>(self.data + index * 8)?)),
            _ => Err(invalid("invalid TIFF offset, byte count or dimension type")),
        }
    }
}
