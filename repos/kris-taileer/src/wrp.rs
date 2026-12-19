use std::fs::File;

use serde::Serialize;

use crate::{Budget, Problem, Span, invalid, le32, read_at};

pub(crate) const MAGIC: &[u8; 4] = b"WRP1";
const VERSION: u8 = 2;
const HEADER: usize = 13;
const MAX_PAYLOAD: usize = 64;
const PACKED_HEADER: usize = 6;
const MAX_PACKED: usize = PACKED_HEADER + MAX_PAYLOAD;
const MAX_RLE: usize = 3 * MAX_PACKED;
const MAX_BODY: usize = 2 * MAX_RLE + 1;

#[derive(Debug, Serialize)]
pub struct WrpMetadata {
    pub container_version: u8,
    pub body_crc32: u32,
    pub frames: usize,
    pub version: u8,
    pub flags: u8,
    #[serde(rename = "type")]
    pub kind: u8,
    pub count: usize,
    pub counter: u32,
    pub layers: Vec<WrpLayer>,
}

#[derive(Debug, Serialize)]
pub struct WrpLayer {
    pub operation: &'static str,
    pub input_bytes: usize,
    pub output_bytes: usize,
}

pub(crate) struct Decoded {
    pub span: Span,
    pub metadata: WrpMetadata,
    pub bytes: [u8; MAX_PAYLOAD],
    pub damaged_signature: Option<[u8; 4]>,
}

pub(crate) fn damaged_prefix(input: &mut File, size: u64) -> std::io::Result<bool> {
    if size < HEADER as u64 + 3 {
        return Ok(false);
    }
    let mut tail = [0; 5];
    read_at(input, 4, &mut tail)?;
    let len = u64::from(le32(&tail, 1));
    if tail[0] != VERSION || !(3..=MAX_BODY as u64).contains(&len) || len > size - HEADER as u64 {
        return Ok(false);
    }
    let mut frame = [0; 1];
    read_at(input, HEADER as u64, &mut frame)?;
    Ok(frame[0] & 7 == 1 && (1..=7).contains(&(frame[0] >> 3)))
}

pub(crate) fn decode(
    input: &mut File,
    size: u64,
    offset: u64,
    infer_signature: bool,
    budget: &mut Budget,
) -> Result<Decoded, Problem> {
    budget.check_time()?;
    let remaining = size
        .checked_sub(offset)
        .ok_or_else(|| invalid("invalid WRP1 offset"))?;
    if remaining < HEADER as u64 {
        return Err(invalid("truncated WRP1 header"));
    }
    let mut header = [0; HEADER];
    read_at(input, offset, &mut header)?;
    let signature: [u8; 4] = header[..4].try_into().unwrap();
    if &signature != MAGIC && !infer_signature {
        return Err(invalid("invalid WRP1 signature"));
    }
    let body_len = u64::from(le32(&header, 5));
    if !(3..=MAX_BODY as u64).contains(&body_len) || body_len > remaining - HEADER as u64 {
        return Err(invalid("invalid WRP1 framed body length"));
    }
    let length = HEADER as u64 + body_len;
    if length > budget.decoder_left {
        return Err(Problem::Limited("decoder input byte budget"));
    }
    let mut body = [0; MAX_BODY];
    let body = &mut body[..body_len as usize];
    read_at(input, offset + HEADER as u64, body)?;
    budget.decoder_left -= length;
    let body_crc32 = le32(&header, 9);
    if crc32fast::hash(body) != body_crc32 {
        return Err(invalid("WRP1 framed body CRC32 mismatch"));
    }
    if header[4] != VERSION {
        return Err(Problem::Unsupported(format!(
            "WRP1 container version {}",
            header[4]
        )));
    }

    let mut packed = [0; MAX_PACKED];
    let (frames, encoded, packed_len) = decode_frames(body, &mut packed)?;
    let packed = &packed[..packed_len];
    if packed.len() < PACKED_HEADER || packed[packed.len() - 1] >> 4 != 0 {
        return Err(invalid(
            "WRP1 bit-packed data has an invalid header or padding",
        ));
    }
    let count_word = u16::from(packed[1] >> 4) | (u16::from(packed[2]) << 4);
    let count = usize::from(count_word.reverse_bits() >> 4);
    if count > MAX_PAYLOAD || PACKED_HEADER + count != packed.len() {
        return Err(invalid(
            "WRP1 reversed count does not match the bit-packed data",
        ));
    }
    if count as u64 > budget.output_left {
        return Err(Problem::Limited("decompressed byte budget"));
    }
    budget.output_left -= count as u64;

    let counter = u32::from_le_bytes([packed[3], packed[4], packed[5] & 0x0f, 0]);
    let mut bytes = [0; MAX_PAYLOAD];
    let mut last = 0u8;
    for (i, byte) in bytes[..count].iter_mut().enumerate() {
        let delta = (packed[5 + i] >> 4) | (packed[6 + i] << 4);
        last = last.wrapping_add(delta);
        *byte = last;
    }
    let layers = [
        ("verify_header_and_crc32", length as usize, body.len()),
        ("remove_frames", body.len(), encoded),
        ("reverse_rolling_xor", encoded, encoded),
        ("swap_nibbles", encoded, encoded),
        ("expand_rle", encoded, packed_len),
        ("unpack_lsb_fields", packed_len, count),
        ("reverse_byte_deltas", count, count),
    ]
    .into_iter()
    .map(|(operation, input_bytes, output_bytes)| WrpLayer {
        operation,
        input_bytes,
        output_bytes,
    })
    .collect();

    Ok(Decoded {
        span: Span { offset, length },
        bytes,
        metadata: WrpMetadata {
            container_version: VERSION,
            body_crc32,
            frames,
            version: packed[0] & 7,
            flags: packed[0] >> 3,
            kind: packed[1] & 0x0f,
            count,
            counter: counter.reverse_bits() >> 12,
            layers,
        },
        damaged_signature: (&signature != MAGIC).then_some(signature),
    })
}

enum Rle {
    Literal,
    Count,
    Value(usize),
}

fn decode_frames(
    mut body: &[u8],
    packed: &mut [u8; MAX_PACKED],
) -> Result<(usize, usize, usize), Problem> {
    let mut key = 0xa5u8;
    let mut rle = Rle::Literal;
    let mut encoded = 0;
    let mut output = 0;
    let mut frames = 0;
    while let Some((&header, rest)) = body.split_first() {
        if header == 7 {
            if rest.is_empty() && matches!(rle, Rle::Literal) && frames != 0 {
                return Ok((frames, encoded, output));
            }
            return Err(invalid("invalid WRP1 terminator or incomplete RLE token"));
        }
        let len = usize::from(header >> 3);
        if header & 7 != 1 || !(1..=7).contains(&len) || len > rest.len() {
            return Err(invalid("invalid WRP1 data frame"));
        }
        let (frame, tail) = rest.split_at(len);
        encoded += len;
        if encoded > MAX_RLE {
            return Err(invalid("WRP1 RLE input exceeds the v2 payload bound"));
        }
        frames += 1;
        for &byte in frame {
            let byte = (byte ^ key).rotate_left(4);
            key = key.wrapping_mul(31).wrapping_add(17);
            rle = match rle {
                Rle::Literal if byte == 0 => Rle::Count,
                Rle::Literal => {
                    append_run(packed, &mut output, byte, 1)?;
                    Rle::Literal
                }
                Rle::Count if byte != 0 => Rle::Value(usize::from(byte)),
                Rle::Count => return Err(invalid("zero WRP1 RLE run length")),
                Rle::Value(count) => {
                    append_run(packed, &mut output, byte, count)?;
                    Rle::Literal
                }
            };
        }
        body = tail;
    }
    Err(invalid("missing WRP1 end frame"))
}

fn append_run(
    packed: &mut [u8; MAX_PACKED],
    offset: &mut usize,
    byte: u8,
    count: usize,
) -> Result<(), Problem> {
    let end = *offset + count;
    let range = packed
        .get_mut(*offset..end)
        .ok_or_else(|| invalid("WRP1 RLE expansion exceeds the v2 payload bound"))?;
    range.fill(byte);
    *offset = end;
    Ok(())
}
