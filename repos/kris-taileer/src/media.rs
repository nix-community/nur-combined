use std::fs::File;
use std::io::{self, Read, Seek, SeekFrom};

use crate::{Codec, Coverage, Engine, Finding, Problem, Span, Status, image, invalid, range};

pub(crate) mod container;
pub(crate) mod wave;

pub(crate) const ID3: &[u8] = b"ID3";
pub(crate) const FLAC: &[u8] = b"fLaC";
const METADATA_LIMIT: u64 = 16 * 1024 * 1024;

#[derive(Clone, Copy)]
pub(crate) enum Format {
    Id3,
    Flac,
}

impl Format {
    pub(crate) fn lookahead(self) -> usize {
        match self {
            Self::Id3 => 10,
            Self::Flac => 8,
        }
    }

    pub(crate) fn plausible(self, header: &[u8]) -> bool {
        match self {
            Self::Id3 => matches!(header[3], 2..=4) && header[6..10].iter().all(|&byte| byte < 128),
            Self::Flac => header[4] & 127 == 0 && &header[5..8] == b"\0\0\x22",
        }
    }
}

struct Picture {
    span: Span,
    kind: image::Kind,
    picture_type: u32,
}

impl Engine<'_> {
    pub(crate) fn extract_media_metadata(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
        format: Format,
        covered: &mut Coverage,
    ) -> io::Result<()> {
        let name = match format {
            Format::Id3 => "id3",
            Format::Flac => "flac-metadata",
        };
        let length = size - offset;
        let mut finding = Finding::new(id, name, offset);
        let mut reader = range::Reader::new(input, Span { offset, length }, &self.budget);
        let result = match format {
            Format::Id3 => id3(&mut reader, offset, length, &mut self.budget),
            Format::Flac => flac(&mut reader, offset, length, &mut self.budget),
        };
        let limit = reader.finish(&mut self.budget);
        let (length, pictures) = match limit.map_or(result, |reason| Err(Problem::Limited(reason)))
        {
            Ok(result) => result,
            Err(error) => {
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(());
            }
        };
        finding.span = Some(Span { offset, length });
        finding
            .evidence
            .push("media metadata record sizes and bounds checked");
        let parent = self.report.findings.len();
        self.report.findings.push(finding);
        for picture in pictures {
            let mut finding = Finding::new(id, "cover-art", picture.span.offset);
            finding.span = Some(picture.span);
            finding.container_offset = Some(offset);
            finding.name = Some(format!("picture type {}", picture.picture_type));
            let result = (|| {
                let parsed = image::probe(
                    input,
                    picture.span.offset + picture.span.length,
                    picture.span.offset,
                    picture.kind,
                    &mut self.budget,
                )?
                .ok_or_else(|| invalid("cover image structure not recognized"))?;
                if parsed.span != picture.span {
                    return Err(invalid("cover image does not match declared range"));
                }
                let decoded = self.decode(
                    input,
                    picture.span,
                    Codec::Stored,
                    Some(picture.span.length),
                )?;
                finding.output =
                    Some(self.store_with_extension(id, decoded.output, parsed.kind.extension())?);
                finding
                    .evidence
                    .push("cover image boundaries independently verified");
                Ok(())
            })();
            if let Err(error) = result {
                finding.failed(error)?;
                self.report.findings[parent].status = Status::Partial;
            }
            covered.retain_output(&finding);
            self.report.findings.push(finding);
        }
        Ok(())
    }
}

fn id3(
    reader: &mut range::Reader<'_>,
    offset: u64,
    available: u64,
    budget: &mut crate::Budget,
) -> Result<(u64, Vec<Picture>), Problem> {
    let mut header = [0; 10];
    reader.read_exact(&mut header)?;
    let version = header[3];
    if !header.starts_with(ID3) || !matches!(version, 3 | 4) || header[4] == 255 {
        return Err(Problem::Unsupported("ID3 tag version".into()));
    }
    let flags = header[5];
    if flags & 0x80 != 0 {
        return Err(Problem::Unsupported(
            "ID3 tag-wide unsynchronization".into(),
        ));
    }
    let reserved = if version == 4 { 0x0f } else { 0x1f };
    if flags & reserved != 0 {
        return Err(invalid("invalid ID3 tag flags"));
    }
    let length = u64::from(syncsafe(&header[6..])?);
    let footer_size = if version == 4 && flags & 0x10 != 0 {
        10
    } else {
        0
    };
    let span = checked_end(10, length + footer_size, available)?;
    if length > METADATA_LIMIT {
        return Err(Problem::Limited("ID3 tag size"));
    }
    let mut frames = vec![0; length as usize];
    reader.read_exact(&mut frames)?;
    if footer_size != 0 {
        let mut footer = [0; 10];
        reader.read_exact(&mut footer)?;
        if &footer[..3] != b"3DI" || footer[3..] != header[3..] {
            return Err(invalid("invalid ID3 footer"));
        }
    }
    let mut cursor = 0;
    if flags & 0x40 != 0 {
        let size = frames
            .get(..4)
            .ok_or_else(|| invalid("truncated ID3 extended header"))?;
        let end = if version == 4 {
            u64::from(syncsafe(size)?)
        } else {
            u64::from(be32(size)) + 4
        };
        if end < 6 || end > frames.len() as u64 {
            return Err(invalid("invalid ID3 extended header size"));
        }
        cursor = end as usize;
    }
    let mut pictures = Vec::new();
    while cursor < frames.len() && frames[cursor] != 0 {
        budget.check_time()?;
        budget.charge_entry()?;
        let frame = frames
            .get(cursor..cursor + 10)
            .ok_or_else(|| invalid("truncated ID3 frame header"))?;
        if !frame[..4]
            .iter()
            .all(|byte| byte.is_ascii_uppercase() || byte.is_ascii_digit())
        {
            return Err(invalid("invalid ID3 frame identifier"));
        }
        let length = if version == 4 {
            syncsafe(&frame[4..8])?
        } else {
            be32(&frame[4..8])
        };
        let start = cursor + 10;
        cursor = checked_end(start as u64, u64::from(length), frames.len() as u64)? as usize;
        if &frame[..4] == b"APIC" && frame[9] == 0 {
            let payload = &frames[start..cursor];
            if let Some((position, kind, picture_type)) = apic(payload)? {
                pictures.push(Picture {
                    span: Span {
                        offset: offset + 10 + start as u64 + position as u64,
                        length: (payload.len() - position) as u64,
                    },
                    kind,
                    picture_type,
                });
            }
        }
    }
    Ok((span, pictures))
}

fn apic(bytes: &[u8]) -> Result<Option<(usize, image::Kind, u32)>, Problem> {
    let encoding = *bytes
        .first()
        .ok_or_else(|| invalid("empty ID3 APIC frame"))?;
    let mime_end = terminated(&bytes[1..], 1)? + 1;
    let picture_type = u32::from(
        *bytes
            .get(mime_end)
            .ok_or_else(|| invalid("missing ID3 picture type"))?,
    );
    let desc = mime_end + 1;
    let width = match encoding {
        0 | 3 => 1,
        1 | 2 => 2,
        _ => return Err(invalid("invalid ID3 description encoding")),
    };
    let position = desc + terminated(&bytes[desc..], width)?;
    let mime = &bytes[1..mime_end - 1];
    Ok(picture_kind(mime).map(|kind| (position, kind, picture_type)))
}

fn flac(
    reader: &mut range::Reader<'_>,
    offset: u64,
    available: u64,
    budget: &mut crate::Budget,
) -> Result<(u64, Vec<Picture>), Problem> {
    let mut magic = [0; 4];
    reader.read_exact(&mut magic)?;
    if magic != FLAC {
        return Err(invalid("invalid FLAC metadata marker"));
    }
    let mut next = 4;
    let mut pictures = Vec::new();
    loop {
        budget.check_time()?;
        budget.charge_entry()?;
        let mut header = [0; 4];
        reader.read_exact(&mut header)?;
        let length = u64::from(be32(&[0, header[1], header[2], header[3]]));
        let kind = header[0] & 127;
        if (next == 4 && (kind != 0 || length != 34)) || kind == 127 {
            return Err(invalid("invalid FLAC metadata block type or length"));
        }
        let start = next + 4;
        next = checked_end(start, length, available)?;
        if next > METADATA_LIMIT {
            return Err(Problem::Limited("FLAC metadata size"));
        }
        if kind == 6 {
            let mut bytes = vec![0; length as usize];
            reader.read_exact(&mut bytes)?;
            let mut fields = bytes.as_slice();
            let picture_type = consume_number(&mut fields)?;
            let mime_length = consume_number(&mut fields)?;
            let mime = consume(&mut fields, mime_length as usize)?;
            let desc_length = consume_number(&mut fields)?;
            consume(&mut fields, desc_length as usize)?;
            consume(&mut fields, 16)?;
            let size = consume_number(&mut fields)?;
            if fields.len() != size as usize {
                return Err(invalid("FLAC picture data size mismatch"));
            }
            if let Some(kind) = picture_kind(mime) {
                pictures.push(Picture {
                    span: Span {
                        offset: offset + next - u64::from(size),
                        length: u64::from(size),
                    },
                    kind,
                    picture_type,
                });
            }
        } else {
            reader.seek(SeekFrom::Start(next))?;
        }
        if header[0] & 128 != 0 {
            return Ok((next, pictures));
        }
    }
}

fn picture_kind(mime: &[u8]) -> Option<image::Kind> {
    match mime {
        b"image/jpeg" | b"image/jpg" => Some(image::Kind::Jpeg),
        b"image/png" => Some(image::Kind::Png),
        b"image/gif" => Some(image::Kind::Gif),
        b"image/webp" => Some(image::Kind::Webp),
        b"image/bmp" => Some(image::Kind::Bmp),
        b"image/tiff" => Some(image::Kind::Tiff),
        _ => None,
    }
}

fn terminated(bytes: &[u8], width: usize) -> Result<usize, Problem> {
    bytes
        .chunks_exact(width)
        .position(|group| group.iter().all(|&byte| byte == 0))
        .map(|index| (index + 1) * width)
        .ok_or_else(|| invalid("unterminated media metadata text"))
}

fn syncsafe(bytes: &[u8]) -> Result<u32, Problem> {
    if bytes.iter().any(|&byte| byte >= 128) {
        return Err(invalid("invalid ID3 syncsafe integer"));
    }
    Ok(bytes
        .iter()
        .fold(0, |value, &byte| (value << 7) | u32::from(byte)))
}

fn checked_end(start: u64, size: u64, available: u64) -> Result<u64, Problem> {
    start
        .checked_add(size)
        .filter(|&end| end <= available)
        .ok_or_else(|| invalid("media metadata extends beyond input"))
}

fn consume<'a>(bytes: &mut &'a [u8], count: usize) -> Result<&'a [u8], Problem> {
    let (field, remaining) = bytes
        .split_at_checked(count)
        .ok_or_else(|| invalid("truncated FLAC picture fields"))?;
    *bytes = remaining;
    Ok(field)
}

fn consume_number(bytes: &mut &[u8]) -> Result<u32, Problem> {
    Ok(be32(consume(bytes, 4)?))
}

fn be32(bytes: &[u8]) -> u32 {
    u32::from_be_bytes(bytes.try_into().unwrap())
}
