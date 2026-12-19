use std::fs::File;
use std::io::{self, Read, Seek, SeekFrom};

use crate::{
    Budget, Codec, Engine, Finding, Problem, Span, Status, executable::PeImage, invalid, le16,
    le32, range,
};

const POINTER: u32 = 1 << 31;

struct Entry {
    path: String,
    span: Result<Span, Problem>,
}

impl Engine<'_> {
    pub(crate) fn extract_pe_resources(
        &mut self,
        id: usize,
        input: &mut File,
        image: &PeImage,
    ) -> io::Result<()> {
        let Some(directory) = image.directory(2) else {
            return Ok(());
        };
        let mut parent = Finding::new(id, "pe-resources", 0);
        let result = (|| {
            let span = map(image, directory.address, directory.length)?;
            parent.offset = span.offset;
            parent.span = Some(span);
            let mut tree = Tree {
                reader: range::Reader::new(input, span, &self.budget),
                length: span.length as u32,
                image,
                stack: Vec::new(),
                path: Vec::new(),
                entries: Vec::new(),
            };
            let result = tree.walk(0, &mut self.budget);
            if let Some(reason) = tree.reader.finish(&mut self.budget) {
                return Err(Problem::Limited(reason));
            }
            result?;
            Ok(tree.entries)
        })();
        let entries = match result {
            Ok(entries) => entries,
            Err(error) => {
                parent.failed(error)?;
                self.report.findings.push(parent);
                return Ok(());
            }
        };
        let start = parent.offset;
        parent
            .evidence
            .push("PE resource tree bounds, branch names and cycle checks passed");
        let index = self.report.findings.len();
        self.report.findings.push(parent);
        let mut inno = false;
        for entry in entries {
            if !inno
                && entry.path.starts_with("10/11111/")
                && let Ok(span) = entry.span.as_ref()
            {
                inno = self.extract_inno(id, input, *span, image.overlay.offset)?;
            }
            let mut finding = Finding::new(id, "pe-resource", start);
            finding.container_offset = Some(start);
            finding.name = Some(entry.path);
            let result = (|| {
                let span = entry.span?;
                finding.offset = span.offset;
                finding.span = Some(span);
                let decoded = self.decode(input, span, Codec::Stored, Some(span.length))?;
                finding.output = Some(self.store(id, decoded.output)?);
                finding
                    .evidence
                    .push("resource data RVA and length mapped to section bytes");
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

struct Tree<'a> {
    reader: range::Reader<'a>,
    length: u32,
    image: &'a PeImage,
    stack: Vec<u32>,
    path: Vec<String>,
    entries: Vec<Entry>,
}

impl Tree<'_> {
    fn walk(&mut self, offset: u32, budget: &mut Budget) -> Result<(), Problem> {
        budget.check_time()?;
        if self.stack.len() >= 16 {
            return Err(Problem::Limited("PE resource directory depth"));
        }
        if self.stack.contains(&offset) {
            return Err(invalid("cyclic PE resource directory"));
        }
        let header = self.read::<16>(offset)?;
        let named = u32::from(le16(&header, 12));
        let count = named + u32::from(le16(&header, 14));
        let start = offset + 16;
        if (self.length - start) / 8 < count {
            return Err(invalid(
                "PE resource directory entries exceed the directory",
            ));
        }
        self.stack.push(offset);
        for index in 0..count {
            budget.charge_entry()?;
            let entry = self.read::<8>(start + index * 8)?;
            let name = le32(&entry, 0);
            if (name & POINTER != 0) != (index < named) {
                return Err(invalid(
                    "PE resource name flag disagrees with directory counts",
                ));
            }
            let label = if name & POINTER != 0 {
                self.name(name & !POINTER)?
            } else if name <= u16::MAX.into() {
                name.to_string()
            } else {
                return Err(invalid("invalid numeric PE resource identifier"));
            };
            self.path.push(label);
            let destination = le32(&entry, 4);
            if destination & POINTER != 0 {
                self.walk(destination & !POINTER, budget)?;
            } else {
                let leaf = self.read::<16>(destination)?;
                self.entries.push(Entry {
                    path: self.path.join("/"),
                    span: map(self.image, le32(&leaf, 0), le32(&leaf, 4)),
                });
            }
            self.path.pop();
        }
        self.stack.pop();
        Ok(())
    }

    fn name(&mut self, offset: u32) -> Result<String, Problem> {
        let length = le16(&self.read::<2>(offset)?, 0);
        if length == 0 || length > 4096 {
            return Err(invalid("invalid PE resource name length"));
        }
        let mut bytes = vec![0; usize::from(length) * 2];
        self.seek(offset + 2, bytes.len() as u32)?;
        self.reader.read_exact(&mut bytes)?;
        let decoded: Result<String, _> = char::decode_utf16(
            bytes
                .as_chunks::<2>()
                .0
                .iter()
                .copied()
                .map(u16::from_le_bytes),
        )
        .collect();
        let name = decoded.map_err(|_| invalid("invalid UTF-16 PE resource name"))?;
        if name.chars().any(char::is_control) {
            return Err(invalid("control character in PE resource name"));
        }
        Ok(name)
    }

    fn read<const N: usize>(&mut self, offset: u32) -> Result<[u8; N], Problem> {
        let mut bytes = [0; N];
        self.seek(offset, N as u32)?;
        self.reader.read_exact(&mut bytes)?;
        Ok(bytes)
    }

    fn seek(&mut self, offset: u32, length: u32) -> Result<(), Problem> {
        if offset > self.length || length > self.length - offset {
            return Err(invalid("PE resource pointer outside the directory"));
        }
        self.reader.seek(SeekFrom::Start(u64::from(offset)))?;
        Ok(())
    }
}

fn map(image: &PeImage, address: u32, length: u32) -> Result<Span, Problem> {
    let length = u64::from(length);
    let mut ranges = image.sections.iter().filter_map(|section| {
        let relative = u64::from(address.checked_sub(section.rva)?);
        if relative >= section.raw.length || length > section.raw.length - relative {
            return None;
        }
        Some(Span {
            offset: section.raw.offset + relative,
            length,
        })
    });
    let span = ranges
        .next()
        .ok_or_else(|| invalid("PE resource RVA outside file-backed section ranges"))?;
    if ranges.next().is_some() {
        return Err(invalid("ambiguous PE resource RVA"));
    }
    Ok(span)
}
