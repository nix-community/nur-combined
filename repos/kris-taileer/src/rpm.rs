use std::fs::File;
use std::io::{self, Read, Seek, SeekFrom};

use crate::{Codec, Engine, Finding, Problem, Span, archive, invalid, range, read_at};

pub(crate) const MAGIC: &[u8] = b"\xed\xab\xee\xdb";
const HEADER_MAGIC: &[u8] = b"\x8e\xad\xe8\x01\0\0\0\0";
const HEADER_LIMIT: u64 = 16 * 1024 * 1024;

impl Engine<'_> {
    pub(crate) fn extract_rpm(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
    ) -> io::Result<Option<Span>> {
        let mut finding = Finding::new(id, "rpm", offset);
        let mut source = range::Reader::new(
            input,
            Span {
                offset,
                length: size - offset,
            },
            &self.budget,
        );
        let result = probe(&mut source, size - offset);
        let limited = source.finish(&mut self.budget);
        let result = limited.map_or(result, |reason| Err(Problem::Limited(reason)));
        let span = match result.and_then(|(start, codec)| {
            let payload = Span {
                offset: offset + start,
                length: size - offset - start,
            };
            let mut decoded = self.decode(input, payload, codec, None)?;
            let length = decoded.output.size;
            let file = decoded.output.file.as_file_mut();
            let mut magic = [0; 6];
            if length >= 6 {
                read_at(file, 0, &mut magic)?;
            }
            if &magic == b"07070X" {
                return Err(Problem::Unsupported(
                    "RPM payload with stripped CPIO headers".into(),
                ));
            }
            let (_, cpio) = archive::probe(file, 0, length, archive::Kind::Cpio, &mut self.budget)?;
            let mut padding = range::Reader::new(
                file,
                Span {
                    offset: cpio.length,
                    length: length - cpio.length,
                },
                &self.budget,
            );
            let checked = zero_padding(&mut padding);
            let limit = padding.finish(&mut self.budget);
            limit.map_or(checked, |reason| Err(Problem::Limited(reason)))?;
            let span = Span {
                offset,
                length: start + decoded.read,
            };
            finding.output = Some(self.store_with_extension(id, decoded.output, "cpio")?);
            finding.span = Some(span);
            finding
                .evidence
                .push("RPM header tables and decoded CPIO range verified");
            Ok(span)
        }) {
            Ok(span) => Some(span),
            Err(error) => {
                finding.failed(error)?;
                None
            }
        };
        self.report.findings.push(finding);
        Ok(span)
    }
}

fn probe(reader: &mut range::Reader<'_>, length: u64) -> Result<(u64, Codec), Problem> {
    let mut lead = [0; 96];
    reader.read_exact(&mut lead)?;
    if &lead[..4] != MAGIC || !matches!(lead[4], 3 | 4) {
        return Err(invalid("invalid RPM lead"));
    }
    let (_, _, signature_end) = header(reader, 96, length)?;
    let start = signature_end.next_multiple_of(8);
    let (count, data, payload) = header(reader, start, length)?;
    let mut format = None;
    let mut compressor = None;
    for index in 0..count {
        let mut tag = [0; 16];
        reader.seek(SeekFrom::Start(start + 16 + 16 * index))?;
        reader.read_exact(&mut tag)?;
        let id = network_u32(&tag[..4]);
        if !matches!(id, 1124 | 1125) {
            continue;
        }
        if network_u32(&tag[4..8]) != 6 || network_u32(&tag[12..]) != 1 {
            return Err(invalid("invalid RPM payload tag type or count"));
        }
        let offset = data + u64::from(network_u32(&tag[8..12]));
        if offset >= payload {
            return Err(invalid("RPM payload tag outside header store"));
        }
        reader.seek(SeekFrom::Start(offset))?;
        let mut bytes = [0; 16];
        let size = (payload - offset).min(bytes.len() as u64) as usize;
        reader.read_exact(&mut bytes[..size])?;
        let end = memchr::memchr(0, &bytes[..size])
            .ok_or_else(|| invalid("unterminated RPM payload tag"))?;
        let value = bytes[..end].to_vec();
        let tag = if id == 1124 {
            &mut format
        } else {
            &mut compressor
        };
        if tag.replace(value).is_some() {
            return Err(invalid("duplicate RPM payload tag"));
        }
    }
    if format.as_deref().is_some_and(|format| format != b"cpio") {
        return Err(Problem::Unsupported("RPM payload other than CPIO".into()));
    }
    let codec = match compressor.as_deref() {
        None | Some(b"gzip") => Codec::Gzip {
            damaged_signature: None,
        },
        Some(b"bzip2") => Codec::Bzip2,
        Some(b"xz") => Codec::Xz {
            damaged_signature: None,
        },
        Some(b"zstd") => Codec::Zstd,
        _ => return Err(Problem::Unsupported("RPM payload compressor".into())),
    };
    Ok((payload, codec))
}

fn header(
    reader: &mut range::Reader<'_>,
    start: u64,
    length: u64,
) -> Result<(u64, u64, u64), Problem> {
    if length
        .checked_sub(start)
        .is_none_or(|remaining| remaining < 16)
    {
        return Err(invalid("truncated RPM header"));
    }
    reader.seek(SeekFrom::Start(start))?;
    let mut bytes = [0; 16];
    reader.read_exact(&mut bytes)?;
    if &bytes[..8] != HEADER_MAGIC {
        return Err(invalid("invalid RPM header magic"));
    }
    let count = u64::from(network_u32(&bytes[8..12]));
    let table_size = 16 * count;
    let data_size = u64::from(network_u32(&bytes[12..]));
    if table_size + data_size > HEADER_LIMIT {
        return Err(Problem::Limited("RPM header size"));
    }
    if table_size + data_size > length - start - 16 {
        return Err(invalid("truncated RPM header table or data"));
    }
    let data = start + 16 + table_size;
    Ok((count, data, data + data_size))
}

fn network_u32(bytes: &[u8]) -> u32 {
    u32::from_be_bytes(bytes.try_into().unwrap())
}

fn zero_padding(reader: &mut impl Read) -> Result<(), Problem> {
    let mut bytes = [0; 8192];
    loop {
        let count = reader.read(&mut bytes)?;
        if count == 0 {
            return Ok(());
        }
        if bytes[..count].iter().any(|&byte| byte != 0) {
            return Err(invalid("nonzero data follows RPM CPIO archive"));
        }
    }
}
