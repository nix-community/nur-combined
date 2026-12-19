use std::fs::File;
use std::io::{self, Read, Seek, SeekFrom};

use crate::{Budget, Engine, Finding, Problem, Span, codec, invalid, le16, le32, range};

pub(crate) const MAGIC: &[u8] = b"\x3a\xff\x26\xed";

#[derive(Clone, Copy)]
enum Data {
    Raw(u64),
    Fill([u8; 4]),
}

enum Chunk {
    Bytes(Data, u64),
    Checksum(u32),
}

struct Image {
    length: u64,
    expanded: u64,
    checksum: u32,
    holes: bool,
    chunks: Vec<Chunk>,
}

impl Engine<'_> {
    pub(crate) fn extract_sparse(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
    ) -> io::Result<Option<Span>> {
        let available = size - offset;
        let mut finding = Finding::new(id, "android-sparse", offset);
        let mut reader = range::Reader::new(
            input,
            Span {
                offset,
                length: available,
            },
            &self.budget,
        );
        let image = probe(&mut reader, available, &mut self.budget);
        let limit = reader.finish(&mut self.budget);
        let result = limit
            .map_or(image, |reason| Err(Problem::Limited(reason)))
            .and_then(|image| {
                let span = Span {
                    offset,
                    length: image.length,
                };
                finding.span = Some(span);
                let mut reader = range::Reader::new(input, span, &self.budget);
                let result = expand(&mut reader, &image, self.directory, &mut self.budget);
                let limit = reader.finish(&mut self.budget);
                let output = limit.map_or(result, |reason| Err(Problem::Limited(reason)))?;
                finding.output = Some(self.store_with_extension(id, output, "img")?);
                finding
                    .evidence
                    .push("sparse chunk extents, block totals and available CRC32 values checked");
                if image.holes {
                    finding
                        .evidence
                        .push("declared don't-care blocks expanded as zeroes");
                }
                Ok(span)
            });
        let output = match result {
            Ok(span) => Some(span),
            Err(error) => {
                finding.failed(error)?;
                None
            }
        };
        self.report.findings.push(finding);
        Ok(output)
    }
}

fn probe(
    reader: &mut range::Reader<'_>,
    available: u64,
    budget: &mut Budget,
) -> Result<Image, Problem> {
    let mut header = [0; 28];
    reader.read_exact(&mut header)?;
    if !header.starts_with(MAGIC) {
        return Err(invalid("invalid Android sparse signature"));
    }
    if le16(&header, 4) != 1 {
        return Err(Problem::Unsupported("Android sparse major version".into()));
    }
    let mut position = u64::from(le16(&header, 8));
    let chunk_header = u64::from(le16(&header, 10));
    let block_size = u64::from(le32(&header, 12));
    let expanded = u64::from(le32(&header, 16)) * block_size;
    let count = le32(&header, 20);
    if position < 28
        || position > available
        || chunk_header < 12
        || block_size == 0
        || !block_size.is_multiple_of(4)
        || count == 0
    {
        return Err(invalid("invalid Android sparse header sizes"));
    }
    if expanded > budget.output_left {
        return Err(Problem::Limited("decompressed byte budget"));
    }
    let mut chunks = Vec::new();
    let mut written = 0u64;
    let mut holes = false;
    for _ in 0..count {
        budget.check_time()?;
        budget.charge_entry()?;
        if available - position < chunk_header {
            return Err(invalid("truncated Android sparse chunk header"));
        }
        let mut raw = [0; 12];
        reader.seek(SeekFrom::Start(position))?;
        reader.read_exact(&mut raw)?;
        let kind = le16(&raw, 0);
        let length = u64::from(le32(&raw, 4)) * block_size;
        let stored = u64::from(le32(&raw, 8));
        if stored < chunk_header || stored > available - position {
            return Err(invalid("Android sparse chunk exceeds its source"));
        }
        written = written
            .checked_add(length)
            .filter(|&size| size <= expanded)
            .ok_or_else(|| invalid("Android sparse chunks exceed declared block count"))?;
        let data = position + chunk_header;
        let payload = stored - chunk_header;
        let chunk = match (kind, payload) {
            (0xcac1, size) if size == length => Chunk::Bytes(Data::Raw(data), length),
            (0xcac2, 4) => {
                reader.seek(SeekFrom::Start(data))?;
                let mut pattern = [0; 4];
                reader.read_exact(&mut pattern)?;
                Chunk::Bytes(Data::Fill(pattern), length)
            }
            (0xcac3, 0) => {
                holes |= length != 0;
                Chunk::Bytes(Data::Fill([0; 4]), length)
            }
            (0xcac4, 4) if length == 0 => {
                reader.seek(SeekFrom::Start(data))?;
                let mut checksum = [0; 4];
                reader.read_exact(&mut checksum)?;
                Chunk::Checksum(u32::from_le_bytes(checksum))
            }
            _ => return Err(invalid("invalid Android sparse chunk type or size")),
        };
        chunks.push(chunk);
        position += stored;
    }
    if written != expanded {
        return Err(invalid("Android sparse block count mismatch"));
    }
    Ok(Image {
        length: position,
        expanded,
        checksum: le32(&header, 24),
        holes,
        chunks,
    })
}

fn expand(
    reader: &mut range::Reader<'_>,
    image: &Image,
    directory: &std::path::Path,
    budget: &mut Budget,
) -> Result<codec::Output, Problem> {
    let mut pending = image.chunks.iter();
    let mut current: Option<(Data, u64, u64)> = None;
    let mut crc = crc32fast::Hasher::new();
    let output = codec::capture(directory, budget, Some(image.expanded), |buffer| {
        loop {
            match current {
                Some((data, progress, total)) if progress < total => {
                    let count = (total - progress).min(buffer.len() as u64) as usize;
                    let output = &mut buffer[..count];
                    match data {
                        Data::Raw(offset) => {
                            reader.seek(SeekFrom::Start(offset + progress))?;
                            reader.read_exact(output)?;
                        }
                        Data::Fill(pattern) => {
                            for (index, byte) in output.iter_mut().enumerate() {
                                *byte = pattern[(((progress & 3) as usize) + index) & 3];
                            }
                        }
                    }
                    crc.update(output);
                    current = Some((data, progress + count as u64, total));
                    return Ok(count);
                }
                _ => match pending.next() {
                    Some(&Chunk::Bytes(data, length)) => current = Some((data, 0, length)),
                    Some(&Chunk::Checksum(expected)) => {
                        if crc.clone().finalize() != expected {
                            return Err(invalid("Android sparse chunk CRC32 mismatch"));
                        }
                    }
                    None => return Ok(0),
                },
            }
        }
    })?;
    if image.checksum != 0 && crc.finalize() != image.checksum {
        return Err(invalid("Android sparse image CRC32 mismatch"));
    }
    Ok(output)
}
