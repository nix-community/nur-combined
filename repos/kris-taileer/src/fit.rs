use std::collections::HashSet;
use std::fs::File;
use std::io::{self, BufRead, BufReader, Read, Seek, SeekFrom};

use sha2::{Digest, Sha384, Sha512};

use crate::{Budget, Codec, Engine, Finding, Problem, Span, Status, codec, invalid, range};

pub(crate) const MAGIC: &[u8; 4] = b"\xd0\x0d\xfe\xed";
const METADATA_LIMIT: usize = 1024 * 1024;

#[derive(Default)]
struct Image {
    name: String,
    inline: Option<Span>,
    position: Option<u64>,
    offset: Option<u64>,
    length: Option<u64>,
    hashes: Vec<Hash>,
}

#[derive(Default)]
struct Hash {
    algorithm: Option<Vec<u8>>,
    expected: Option<Vec<u8>>,
}

impl Image {
    fn span(&self, tree: Span, available: u64) -> Result<Span, Problem> {
        match (self.inline, self.position, self.offset, self.length) {
            (Some(inline), None, None, None) => Ok(Span {
                offset: tree.offset + inline.offset,
                length: inline.length,
            }),
            (None, position, offset, Some(length)) if position.is_some() ^ offset.is_some() => {
                let start = position
                    .or_else(|| tree.length.next_multiple_of(4).checked_add(offset?))
                    .ok_or_else(|| invalid("FIT external data offset overflow"))?;
                if start < tree.length || start > available || length > available - start {
                    return Err(invalid("FIT external data outside input bounds"));
                }
                Ok(Span {
                    offset: tree.offset + start,
                    length,
                })
            }
            _ => Err(invalid("missing or conflicting FIT data properties")),
        }
    }
}

impl Engine<'_> {
    pub(crate) fn extract_fit(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
    ) -> io::Result<()> {
        let region = Span {
            offset,
            length: size - offset,
        };
        let mut reader = BufReader::new(range::Reader::new(input, region, &self.budget));
        let result = parse(&mut reader, region.length, &mut self.budget);
        let limit = reader.into_inner().finish(&mut self.budget);
        let mut parent = Finding::new(id, "fit", offset);
        let (tree_length, images) =
            match limit.map_or(result, |reason| Err(Problem::Limited(reason))) {
                Ok(Some(tree)) => tree,
                Ok(None) => return Ok(()),
                Err(error) => {
                    parent.failed(error)?;
                    self.report.findings.push(parent);
                    return Ok(());
                }
            };
        let tree = Span {
            offset,
            length: tree_length,
        };
        let images = images
            .into_iter()
            .map(|image| {
                let span = image.span(tree, region.length);
                (image, span)
            })
            .collect::<Vec<_>>();
        let end = images
            .iter()
            .filter_map(|(_, span)| span.as_ref().ok())
            .map(|span| span.offset + span.length)
            .max()
            .unwrap_or(offset)
            .max(offset + tree_length);
        parent.span = Some(Span {
            offset,
            length: end - offset,
        });
        parent
            .evidence
            .push("FIT tree and described component ranges checked");
        let index = self.report.findings.len();
        self.report.findings.push(parent);
        for (image, span) in images {
            let mut finding = Finding::new(id, "fit-image", offset);
            finding.container_offset = Some(offset);
            finding.name = Some(image.name);
            let result = (|| {
                let span = span?;
                finding.offset = span.offset;
                finding.span = Some(span);
                let mut decoded = self.decode(input, span, Codec::Stored, Some(span.length))?;
                let supported = verify(&mut decoded, &image.hashes, &self.budget)?;
                finding.output = Some(self.store(id, decoded.output)?);
                finding
                    .evidence
                    .push("FIT image payload extracted from the declared byte range");
                if supported != 0 {
                    finding
                        .evidence
                        .push("declared FIT image checksums and digests verified");
                }
                if supported != image.hashes.len() {
                    finding.status = Status::Partial;
                    finding.detail = Some("unsupported FIT digest algorithm".into());
                    self.report.findings[index].status = Status::Partial;
                }
                Ok(())
            })();
            if let Err(error) = result {
                finding.failed(error)?;
                self.report.findings[index].status = Status::Partial;
            }
            self.report.findings.push(finding);
        }
        Ok(())
    }
}

fn parse(
    reader: &mut BufReader<range::Reader<'_>>,
    available: u64,
    budget: &mut Budget,
) -> Result<Option<(u64, Vec<Image>)>, Problem> {
    let mut header = [0; 40];
    reader.read_exact(&mut header)?;
    let [
        magic,
        length,
        structure,
        strings,
        reserved,
        version,
        compatible,
        _,
        names,
        tokens,
    ] = std::array::from_fn(|index| {
        u64::from(u32::from_be_bytes(header.as_chunks::<4>().0[index]))
    });
    if magic != u64::from(u32::from_be_bytes(*MAGIC))
        || version < 17
        || compatible > 17
        || length > available
        || reserved < 40
        || !reserved.is_multiple_of(8)
        || reserved + 16 > structure
        || !structure.is_multiple_of(4)
        || structure + tokens > strings
        || strings + names > length
        || tokens < 16
    {
        return Err(invalid("invalid flattened devicetree header geometry"));
    }
    if names > METADATA_LIMIT as u64 {
        return Err(Problem::Limited("FIT property name table limit"));
    }
    reader.seek(SeekFrom::Start(reserved))?;
    loop {
        budget.charge_entry()?;
        let mut entry = [0; 16];
        reader.read_exact(&mut entry)?;
        if entry == [0; 16] {
            break;
        }
        if reader.stream_position()? + 16 > structure {
            return Err(invalid("unterminated FIT memory reservation table"));
        }
    }
    reader.seek(SeekFrom::Start(strings))?;
    let mut names_bytes = vec![0; names as usize];
    reader.read_exact(&mut names_bytes)?;
    reader.seek(SeekFrom::Start(structure))?;
    let mut tree = reader.take(tokens);
    let mut depth = 0usize;
    let mut names = HashSet::new();
    let mut within_images = false;
    let mut encountered_images = false;
    let mut root = false;
    let mut images: Vec<Image> = Vec::new();
    let mut in_hash = false;
    while tree.limit() >= 4 {
        budget.check_time()?;
        match word(&mut tree)? {
            1 => {
                if depth >= 64 {
                    return Err(Problem::Limited("FIT node depth limit"));
                }
                budget.charge_entry()?;
                let mut name = Vec::new();
                Read::by_ref(&mut tree).take(256).read_until(0, &mut name)?;
                if name.pop() != Some(0) || name.contains(&b'/') || name.is_empty() != (depth == 0)
                {
                    return Err(invalid("invalid FIT node name"));
                }
                tree.read_exact(&mut [0; 3][..3 - name.len() % 4])?;
                match depth {
                    0 => {
                        if root {
                            return Err(invalid("duplicate FIT root node"));
                        }
                        root = true;
                    }
                    1 if name == b"images" => {
                        if encountered_images {
                            return Err(invalid("duplicate FIT images node"));
                        }
                        encountered_images = true;
                        within_images = true;
                    }
                    2 if within_images => {
                        let name = String::from_utf8(name)
                            .map_err(|_| invalid("invalid FIT image name encoding"))?;
                        if !names.insert(name.clone()) {
                            return Err(invalid("duplicate FIT image name"));
                        }
                        images.push(Image {
                            name,
                            ..Image::default()
                        });
                    }
                    3 if within_images && name.starts_with(b"hash") => {
                        images.last_mut().unwrap().hashes.push(Hash::default());
                        in_hash = true;
                    }
                    _ => (),
                }
                depth += 1;
            }
            2 => {
                depth = depth
                    .checked_sub(1)
                    .ok_or_else(|| invalid("unbalanced FIT structure"))?;
                if depth == 1 {
                    within_images = false;
                }
                if depth == 3 {
                    in_hash = false;
                }
            }
            3 if depth != 0 => {
                let length = u64::from(word(&mut tree)?);
                let name_start = word(&mut tree)? as usize;
                let name = names_bytes
                    .get(name_start..)
                    .and_then(|tail| memchr::memchr(0, tail).map(|end| &tail[..end]))
                    .ok_or_else(|| invalid("invalid FIT property name pointer"))?;
                let padded = length.next_multiple_of(4);
                if padded > tree.limit() {
                    return Err(invalid("FIT property extends outside the structure block"));
                }
                let start = structure + tokens - tree.limit();
                if within_images && depth == 3 {
                    let image = images.last_mut().unwrap();
                    match name {
                        b"data" => set(
                            &mut image.inline,
                            Span {
                                offset: start,
                                length,
                            },
                        )?,
                        b"data-position" => set(&mut image.position, number(&mut tree, length)?)?,
                        b"data-offset" => set(&mut image.offset, number(&mut tree, length)?)?,
                        b"data-size" => set(&mut image.length, number(&mut tree, length)?)?,
                        _ => (),
                    }
                }
                if within_images && depth == 4 && in_hash && matches!(name, b"algo" | b"value") {
                    if length > 128 {
                        return Err(invalid("invalid FIT hash metadata length"));
                    }
                    let hash = images.last_mut().unwrap().hashes.last_mut().unwrap();
                    let mut value = vec![0; length as usize];
                    tree.read_exact(&mut value)?;
                    let slot = if name == b"algo" {
                        &mut hash.algorithm
                    } else {
                        &mut hash.expected
                    };
                    set(slot, value)?;
                }
                let remaining = structure + tokens - start - padded;
                if tree.limit() != remaining {
                    let skip = (tree.limit() - remaining) as i64;
                    tree.get_mut().seek_relative(skip)?;
                    tree.set_limit(remaining);
                }
            }
            4 => (),
            9 if tree.limit() == 0 && (depth == 0) && root => {
                return Ok((!images.is_empty()).then_some((length, images)));
            }
            _ => return Err(invalid("invalid flattened devicetree structure token")),
        }
    }
    Err(invalid("missing flattened devicetree end token"))
}

fn set<T>(slot: &mut Option<T>, value: T) -> Result<(), Problem> {
    if slot.replace(value).is_some() {
        return Err(invalid("duplicate FIT property"));
    }
    Ok(())
}

fn word(reader: &mut impl Read) -> io::Result<u32> {
    let mut value = [0; 4];
    reader.read_exact(&mut value)?;
    Ok(u32::from_be_bytes(value))
}

fn number(reader: &mut impl Read, length: u64) -> Result<u64, Problem> {
    match length {
        4 => Ok(u64::from(word(reader)?)),
        8 => Ok(u64::from(word(reader)?) << 32 | u64::from(word(reader)?)),
        _ => Err(invalid("invalid FIT number width")),
    }
}

fn verify(
    decoded: &mut codec::Decoded,
    hashes: &[Hash],
    budget: &Budget,
) -> Result<usize, Problem> {
    let mut verified = 0;
    for hash in hashes {
        let algorithm = hash
            .algorithm
            .as_deref()
            .ok_or_else(|| invalid("missing FIT hash algorithm"))?;
        let value = hash
            .expected
            .as_deref()
            .ok_or_else(|| invalid("missing FIT hash value"))?;
        let matched = match algorithm {
            b"crc32\0" => value == decoded.crc.to_be_bytes(),
            b"sha1\0" => value == digest::<sha1::Sha1>(decoded.output.file.as_file_mut(), budget)?,
            b"sha256\0" => {
                let encoded: String = value.iter().map(|byte| format!("{byte:02x}")).collect();
                encoded == decoded.output.sha256
            }
            b"sha384\0" => value == digest::<Sha384>(decoded.output.file.as_file_mut(), budget)?,
            b"sha512\0" => value == digest::<Sha512>(decoded.output.file.as_file_mut(), budget)?,
            _ => continue,
        };
        if !matched {
            return Err(invalid("FIT component hash mismatch"));
        }
        verified += 1;
    }
    Ok(verified)
}

fn digest<D: Digest>(file: &mut File, budget: &Budget) -> Result<Vec<u8>, Problem> {
    file.seek(SeekFrom::Start(0))?;
    let mut block = [0; 32768];
    let mut hash = D::new();
    loop {
        budget.check_time()?;
        let count = file.read(&mut block)?;
        if count == 0 {
            return Ok(hash.finalize().to_vec());
        }
        hash.update(&block[..count]);
    }
}
