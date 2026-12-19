use jxl_oxide::{AllocTracker, JxlImage};

use super::{Layout, Source, be32};
use crate::{Problem, Span, invalid, range};

pub(super) const CONTAINER: &[u8; 12] = b"\0\0\0\x0cJXL \x0d\x0a\x87\x0a";
pub(super) const CODESTREAM: &[u8; 2] = b"\xff\x0a";
const INPUT_LIMIT: u64 = 64 * 1024 * 1024;
const ALLOCATION_LIMIT: usize = 128 * 1024 * 1024;

pub(super) fn probe(source: &mut Source<'_>, boxed: bool) -> Result<Layout, Problem> {
    let (length, expected) = if boxed {
        let (length, packed) = boxes(source)?;
        (length, Some(packed))
    } else {
        (source.len, None)
    };
    let mut reader = range::Reader::new(
        source.input,
        Span {
            offset: source.offset,
            length: length.min(INPUT_LIMIT),
        },
        source.budget,
    );
    let decoded = JxlImage::builder()
        .alloc_tracker(AllocTracker::with_limit(ALLOCATION_LIMIT))
        .read(&mut reader);
    if let Some(reason) = reader.finish(source.budget) {
        return Err(Problem::Limited(reason));
    }
    source.budget.check_time()?;
    let parsed = match decoded {
        Ok(image) if image.is_loading_done() => image,
        _ if length > INPUT_LIMIT => return Err(Problem::Limited("JPEG XL input limit")),
        Ok(_) => return Err(invalid("truncated JPEG XL codestream")),
        Err(error) => return Err(invalid(format!("invalid JPEG XL codestream: {error}"))),
    };
    let index = parsed
        .num_loaded_frames()
        .checked_sub(1)
        .ok_or_else(|| invalid("JPEG XL frame missing"))?;
    let frame = parsed
        .frame(index)
        .ok_or_else(|| invalid("JPEG XL frame index unavailable"))?;
    let frame_offset = parsed
        .frame_offset(index)
        .ok_or_else(|| invalid("missing JPEG XL frame offset"))?;
    let toc = frame.toc();
    let consumed = frame_offset
        .checked_add(toc.bookmark())
        .and_then(|end| end.checked_add(toc.total_byte_size()))
        .ok_or_else(|| invalid("JPEG XL codestream extent overflow"))? as u64;
    if consumed < 2 || consumed > length || expected.is_some_and(|packed| packed != consumed) {
        return Err(invalid(
            "JPEG XL codestream disagrees with frame or box lengths",
        ));
    }
    Ok(Layout {
        length: if boxed { length } else { consumed },
        dimensions: Some((parsed.width(), parsed.height())),
        evidence: if boxed {
            "JPEG XL box bounds and completed codestream frame lengths checked"
        } else {
            "JPEG XL image header and final codestream frame lengths checked"
        },
    })
}

fn boxes(source: &mut Source<'_>) -> Result<(u64, u64), Problem> {
    if &source.bytes::<12>(0)? != CONTAINER {
        return Err(invalid("invalid JPEG XL container signature"));
    }
    let mut offset = 12;
    let mut packed = 0;
    let mut part = 0;
    let mut complete = false;
    while source.len - offset >= 8 {
        source.budget.charge_entry()?;
        let header = source.bytes::<8>(offset)?;
        let kind = &header[4..];
        if offset == 12 && kind != b"ftyp" {
            return Err(invalid("JPEG XL file type box missing"));
        }
        if !matches!(
            kind,
            b"ftyp"
                | b"jxlc"
                | b"jxlp"
                | b"jxll"
                | b"jxli"
                | b"jbrd"
                | b"xml "
                | b"Exif"
                | b"brob"
                | b"jumb"
                | b"uuid"
                | b"free"
        ) {
            break;
        }
        let (length, header_width) = match be32(&header, 0) {
            0 if source.offset == 0 => (source.len - offset, 8),
            0 => {
                return Err(Problem::Unsupported(
                    "embedded JPEG XL box with open-ended size".into(),
                ));
            }
            1 => (u64::from_be_bytes(source.bytes::<8>(offset + 8)?), 16),
            length => (u64::from(length), 8),
        };
        if length < header_width {
            return Err(invalid("invalid JPEG XL box length"));
        }
        let end = source.end(offset, length)?;
        let start = offset + header_width;
        let payload = length - header_width;
        match kind {
            b"ftyp" if offset == 12 && payload >= 12 && &source.bytes::<4>(start)? == b"jxl " => (),
            b"ftyp" => return Err(invalid("invalid JPEG XL file type box")),
            b"jxlc" if !complete && packed == 0 && payload >= 2 => {
                packed = payload;
                complete = true;
            }
            b"jxlp" if !complete && payload > 4 => {
                let index = be32(&source.bytes::<4>(start)?, 0);
                if index & 0x7fff_ffff != part {
                    return Err(invalid("nonconsecutive JPEG XL codestream pieces"));
                }
                packed += payload - 4;
                part += 1;
                complete = index >> 31 == 1;
            }
            b"jxlc" | b"jxlp" => return Err(invalid("invalid or repeated JPEG XL codestream box")),
            _ => (),
        }
        offset = end;
    }
    if !complete {
        return Err(invalid("JPEG XL codestream boxes incomplete"));
    }
    Ok((offset, packed))
}
