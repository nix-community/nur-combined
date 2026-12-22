use std::fs::File;
use std::io::{self, BufRead, BufReader, Read, Seek, SeekFrom};

use crate::{Budget, JpegImage, Problem, Span, invalid};

pub(crate) const MAGIC: &[u8; 3] = b"\xff\xd8\xff";

pub(crate) fn probe(
    input: &mut File,
    size: u64,
    offset: u64,
    budget: &mut Budget,
) -> Result<(Span, JpegImage), Problem> {
    probe_inner(input, size, offset, budget, false)
}

pub(crate) fn probe_repaired(
    input: &mut File,
    size: u64,
    offset: u64,
    budget: &mut Budget,
) -> Result<(Span, JpegImage), Problem> {
    probe_inner(input, size, offset, budget, true)
}

fn probe_inner(
    input: &mut File,
    size: u64,
    offset: u64,
    budget: &mut Budget,
    repair: bool,
) -> Result<(Span, JpegImage), Problem> {
    let remaining = size - offset;
    let available = remaining.min(budget.decoder_left);
    input.seek(SeekFrom::Start(offset))?;
    let mut data = BufReader::with_capacity(32 * 1024, input.take(available));
    let result = parse(&mut data, budget, repair);
    let fetched = available - data.get_ref().limit();
    budget.decoder_left -= fetched;
    if available < remaining
        && fetched == available
        && matches!(&result, Err(Problem::Io(error)) if error.kind() == io::ErrorKind::UnexpectedEof)
    {
        return Err(Problem::Limited("decoder input byte budget"));
    }
    let span = Span {
        offset,
        length: fetched - data.buffer().len() as u64,
    };
    Ok((span, result?))
}

fn parse(source: &mut impl BufRead, budget: &Budget, repair: bool) -> Result<JpegImage, Problem> {
    if read_segment_word(source)? != 0xffd8 && !repair {
        return Err(invalid("invalid JPEG start marker"));
    }
    let mut frame: Option<Frame> = None;
    let mut scans = 0;
    let mut marker = read_marker(source, budget)?;
    loop {
        budget.check_time()?;
        match marker {
            0xd9 => {
                if let Some(frame) = frame
                    && scans > 0
                {
                    return Ok(JpegImage {
                        scans,
                        ..frame.image
                    });
                }
                return Err(invalid("JPEG end marker before a frame and scan"));
            }
            0xc0..=0xc3 | 0xc5..=0xc7 | 0xc9..=0xcb | 0xcd..=0xcf => {
                if frame.is_some() {
                    return Err(Problem::Unsupported(
                        "JPEG with multiple frame headers".into(),
                    ));
                }
                frame = Some(read_frame(source)?);
            }
            0xda => {
                let frame = frame
                    .as_ref()
                    .ok_or_else(|| invalid("JPEG scan before frame header"))?;
                read_scan(source, frame)?;
                marker = scan_end(source, budget)?;
                scans += 1;
                continue;
            }
            0xc4 | 0xcc | 0xdb | 0xdd | 0xe0..=0xef | 0xfe => {
                let length = segment_length(source)?;
                skip(source, length)?;
            }
            0x00 | 0xd0..=0xd8 => return Err(invalid("unexpected JPEG marker outside a scan")),
            _ => {
                return Err(Problem::Unsupported(format!(
                    "JPEG marker 0xff{marker:02x}"
                )));
            }
        }
        marker = read_marker(source, budget)?;
    }
}

struct Frame {
    image: JpegImage,
    components: [bool; 256],
}

fn read_frame(source: &mut impl BufRead) -> Result<Frame, Problem> {
    let length = segment_length(source)?;
    let mut header = [0; 6];
    if length < header.len() {
        return Err(invalid("JPEG frame header is too short"));
    }
    source.read_exact(&mut header)?;
    let precision = header[0];
    let height = u16::from_be_bytes([header[1], header[2]]);
    let width = u16::from_be_bytes([header[3], header[4]]);
    let count = usize::from(header[5]);
    if width == 0 || count == 0 || !(2..=16).contains(&precision) || length != 6 + count * 3 {
        return Err(invalid("invalid JPEG frame dimensions or component layout"));
    }
    if height == 0 {
        return Err(Problem::Unsupported(
            "JPEG with deferred frame height".into(),
        ));
    }
    let mut components = [false; 256];
    for _ in 0..count {
        let mut component = [0; 3];
        source.read_exact(&mut component)?;
        let id = usize::from(component[0]);
        let sampling = component[1];
        if components[id]
            || !(1..=4).contains(&(sampling >> 4))
            || !(1..=4).contains(&(sampling & 15))
            || component[2] > 3
        {
            return Err(invalid("invalid JPEG frame component"));
        }
        components[id] = true;
    }
    Ok(Frame {
        image: JpegImage {
            width,
            height,
            scans: 0,
        },
        components,
    })
}

fn read_scan(source: &mut impl BufRead, frame: &Frame) -> Result<(), Problem> {
    let length = segment_length(source)?;
    if length < 6 {
        return Err(invalid("JPEG scan header is too short"));
    }
    let count = usize::from(byte(source)?);
    if !(1..=4).contains(&count) || length != 4 + count * 2 {
        return Err(invalid("invalid JPEG scan component layout"));
    }
    let mut unseen = frame.components;
    for _ in 0..count {
        let id = usize::from(byte(source)?);
        if !unseen[id] {
            return Err(invalid("unknown or repeated JPEG scan component"));
        }
        unseen[id] = false;
        byte(source)?;
    }
    skip(source, 3)
}

fn scan_end(source: &mut impl BufRead, budget: &Budget) -> Result<u8, Problem> {
    let mut has_data = false;
    loop {
        budget.check_time()?;
        let bytes = source.fill_buf()?;
        if bytes.is_empty() {
            return Err(io::Error::from(io::ErrorKind::UnexpectedEof).into());
        }
        let Some(marker) = memchr::memchr(0xff, bytes) else {
            let length = bytes.len();
            has_data = true;
            source.consume(length);
            continue;
        };
        has_data |= marker != 0;
        source.consume(marker + 1);
        match marker_code(source, budget)? {
            0x00 => has_data = true,
            0xd0..=0xd7 => (),
            code if has_data => return Ok(code),
            _ => return Err(invalid("empty JPEG entropy-coded scan")),
        }
    }
}

fn read_marker(source: &mut impl BufRead, budget: &Budget) -> Result<u8, Problem> {
    if byte(source)? != 0xff {
        return Err(invalid("expected JPEG marker prefix"));
    }
    marker_code(source, budget)
}

fn marker_code(source: &mut impl BufRead, budget: &Budget) -> Result<u8, Problem> {
    loop {
        budget.check_time()?;
        let code = byte(source)?;
        if code != 0xff {
            return Ok(code);
        }
    }
}

fn segment_length(source: &mut impl Read) -> Result<usize, Problem> {
    usize::from(read_segment_word(source)?)
        .checked_sub(2)
        .ok_or_else(|| invalid("invalid JPEG segment length"))
}

fn read_segment_word(source: &mut impl Read) -> io::Result<u16> {
    let mut word = [0; 2];
    source.read_exact(&mut word)?;
    Ok(u16::from_be_bytes(word))
}

fn byte(source: &mut impl Read) -> io::Result<u8> {
    let mut byte = [0];
    source.read_exact(&mut byte)?;
    Ok(byte[0])
}

fn skip(source: &mut impl BufRead, mut length: usize) -> Result<(), Problem> {
    while length > 0 {
        let size = source.fill_buf()?.len().min(length);
        if size == 0 {
            return Err(io::Error::from(io::ErrorKind::UnexpectedEof).into());
        }
        source.consume(size);
        length -= size;
    }
    Ok(())
}

pub(crate) fn multipart_header(prefix: &[u8], length: u64) -> Option<String> {
    let head = prefix.strip_suffix(b"\r\n\r\n")?;
    let start = head
        .windows(4)
        .rposition(|w| w == b"\r\n--")
        .map_or(0, |p| p + 2);
    let mut lines = std::str::from_utf8(&head[start..]).ok()?.split("\r\n");
    let boundary = lines.next()?.strip_prefix("--")?;
    if !(1..=70).contains(&boundary.len()) || !boundary.bytes().all(|b| b.is_ascii_graphic()) {
        return None;
    }
    let mut jpeg = false;
    let mut size = None;
    for line in lines {
        let (key, value) = line.split_once(':')?;
        if key.eq_ignore_ascii_case("Content-Type") {
            jpeg = value.trim().eq_ignore_ascii_case("image/jpeg");
        } else if key.eq_ignore_ascii_case("Content-Length") {
            if size.is_some() {
                return None;
            }
            size = Some(value.trim().parse::<u64>().ok()?);
        }
    }
    (jpeg && size == Some(length)).then(|| boundary.to_owned())
}

#[cfg(test)]
mod multipart_tests {
    #[test]
    fn checks_length_and_boundary() {
        let bytes =
            b"\xff\xd9\r\n--frame\r\nContent-type: image/jpeg\r\nContent-Length: 42\r\n\r\n";
        assert_eq!(super::multipart_header(bytes, 42).as_deref(), Some("frame"));
        assert_eq!(super::multipart_header(bytes, 43), None);
        assert_eq!(super::multipart_header(&bytes[6..], 42), None);
    }
}
