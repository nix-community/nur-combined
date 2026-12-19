use std::fs::File;
use std::io::{BufRead, BufReader, Read, Seek, SeekFrom};

use crate::{Budget, Problem, Span, invalid, read_at};

pub(crate) const FIRST_ROW: &[u8; 5] = b"0000:";
const MAX_LINE: u64 = 256;
const MAX_ROW_BYTES: usize = 64;
const MAX_OUTPUT: usize = 16 * 1024 * 1024;

pub(crate) fn decode(
    input: &mut File,
    size: u64,
    marker: u64,
    budget: &mut Budget,
) -> Result<(Span, Vec<u8>), Problem> {
    let start = line_start(input, marker)?;
    let remaining = size - start;
    let available = remaining.min(budget.decoder_left);
    input.seek(SeekFrom::Start(start))?;
    let mut reader = BufReader::new(input.take(available));
    let mut bytes = Vec::new();
    let mut line = Vec::with_capacity(MAX_LINE as usize);
    let mut accepted = 0;
    let mut consumed = 0;
    let mut rows = 0;
    let mut decimal = true;
    let mut hexadecimal = true;

    loop {
        budget.check_time()?;
        line.clear();
        let read = reader
            .by_ref()
            .take(MAX_LINE + 1)
            .read_until(b'\n', &mut line)? as u64;
        consumed += read;
        budget.decoder_left -= read;
        if read == 0 {
            if available < remaining {
                return Err(Problem::Limited("decoder input byte budget"));
            }
            break;
        }
        if consumed == available && available < remaining && !line.ends_with(b"\n") {
            return Err(Problem::Limited("decoder input byte budget"));
        }
        let Some((label, data)) = row_fields(&line) else {
            break;
        };
        if rows > 0 && label.iter().all(|&byte| byte == b'0') {
            break;
        }
        if read > MAX_LINE {
            return Err(invalid("hexdump row exceeds its length bound"));
        }
        let label = std::str::from_utf8(label).unwrap();
        let offset = bytes.len() as u64;
        decimal &= label.parse::<u64>().ok() == Some(offset);
        hexadecimal &= u64::from_str_radix(label, 16).ok() == Some(offset);
        if !decimal && !hexadecimal {
            return Err(invalid("hexdump rows have discontinuous offsets"));
        }
        let (row, length) = decode_row(data)?;
        if length > MAX_OUTPUT - bytes.len() {
            return Err(Problem::Limited("hexdump output size"));
        }
        if length as u64 > budget.output_left {
            return Err(Problem::Limited("decompressed byte budget"));
        }
        budget.output_left -= length as u64;
        bytes.extend_from_slice(&row[..length]);
        accepted = consumed;
        rows += 1;
    }
    if rows < 2 {
        return Err(invalid("expected at least two contiguous hexdump rows"));
    }
    Ok((
        Span {
            offset: start,
            length: accepted,
        },
        bytes,
    ))
}

fn line_start(input: &mut File, marker: u64) -> Result<u64, Problem> {
    let length = marker.min(32) as usize;
    let mut left = [0; 32];
    read_at(input, marker - length as u64, &mut left[..length])?;
    let left = &left[..length];
    let zeros = left.iter().rev().take_while(|&&byte| byte == b'0').count();
    let before = &left[..length - zeros];
    let margin = before.rsplit(|&byte| byte == b'\n').next().unwrap();
    if zeros > 12
        || !margin.iter().all(|&byte| matches!(byte, b' ' | b'\t'))
        || marker > length as u64 && margin.len() == before.len()
    {
        return Err(invalid(
            "hexdump offset is not anchored at the start of a line",
        ));
    }
    Ok(marker - zeros as u64)
}

fn row_fields(line: &[u8]) -> Option<(&[u8], &[u8])> {
    let line = line.trim_ascii();
    let colon = memchr::memchr(b':', line)?;
    let (label, rest) = line.split_at(colon);
    if !(4..=16).contains(&label.len()) || !label.iter().all(u8::is_ascii_hexdigit) {
        return None;
    }
    let rest = &rest[1..];
    if !rest.first().is_some_and(u8::is_ascii_whitespace) {
        return None;
    }
    let cells = rest.trim_ascii_start();
    let text_column = cells
        .windows(2)
        .position(|pair| pair == b"  " || pair[0] == b'\t')
        .unwrap_or(cells.len());
    Some((label, &cells[..text_column]))
}

fn decode_row(data: &[u8]) -> Result<([u8; MAX_ROW_BYTES], usize), Problem> {
    let mut row = [0; MAX_ROW_BYTES];
    let mut length = 0;
    for cell in data
        .split(|byte| byte.is_ascii_whitespace())
        .filter(|cell| !cell.is_empty())
    {
        let (pairs, tail) = cell.as_chunks::<2>();
        if !tail.is_empty() {
            return Err(invalid("hexdump row contains an incomplete byte"));
        }
        for [high, low] in pairs {
            if length == MAX_ROW_BYTES {
                return Err(invalid("hexdump row has too many bytes"));
            }
            row[length] = (digit(*high)? << 4) | digit(*low)?;
            length += 1;
        }
    }
    if length == 0 {
        return Err(invalid("empty hexdump row"));
    }
    Ok((row, length))
}

fn digit(byte: u8) -> Result<u8, Problem> {
    match byte {
        b'0'..=b'9' => Ok(byte - b'0'),
        b'a'..=b'f' => Ok(byte - b'a' + 10),
        b'A'..=b'F' => Ok(byte - b'A' + 10),
        _ => Err(invalid("hexdump row contains a non-hexadecimal byte")),
    }
}
