use std::io::{self, Read};
use std::path::Path;

use crate::{Engine, Finding, Problem, Span, Status, codec, invalid, range};

pub(crate) const MAGIC: &[u8] = b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1";
const MAX_SIZE: u64 = 64 * 1024 * 1024;
const MSI_PACKAGE: u128 = 0x000c1084_0000_0000_c000_000000000046;
const MSI_PATCH: u128 = 0x000c1086_0000_0000_c000_000000000046;
const MSI_TRANSFORM: u128 = 0x000c1082_0000_0000_c000_000000000046;

impl Engine<'_> {
    pub(crate) fn extract_compound(
        &mut self,
        id: usize,
        input: &mut std::fs::File,
        offset: u64,
        size: u64,
    ) -> io::Result<()> {
        let length = size - offset;
        let mut finding = Finding::new(id, "cfb", offset);
        if offset == 0 && length > MAX_SIZE {
            finding.failed(Problem::Limited("compound file input size"))?;
            self.report.findings.push(finding);
            return Ok(());
        }
        let span = Span {
            offset,
            length: length.min(MAX_SIZE),
        };
        let container = self.report.findings.len();
        self.report.findings.push(finding);
        let mut reader = range::Reader::new(input, span, &self.budget);
        let result = self.read_compound(id, span, container, &mut reader);
        let limit = reader.finish(&mut self.budget);
        if let Err(error) = limit.map_or(result, |reason| Err(Problem::Limited(reason))) {
            let had_output = self.report.findings[container + 1..]
                .iter()
                .any(|entry| entry.output.is_some());
            self.report.findings[container].failed(error)?;
            if had_output {
                self.report.findings[container].status = Status::Partial;
            }
        }
        Ok(())
    }

    fn read_compound(
        &mut self,
        id: usize,
        range: Span,
        container: usize,
        reader: &mut range::Reader<'_>,
    ) -> Result<(), Problem> {
        let mut compound = cfb::CompoundFile::open(reader).map_err(classify)?;
        let format = match compound.root_entry().clsid().as_u128() {
            MSI_PACKAGE => "msi",
            MSI_PATCH => "msp",
            MSI_TRANSFORM => "mst",
            _ => "cfb",
        };
        let is_installer = format != "cfb";
        let archive = &mut self.report.findings[container];
        archive.format = format;
        archive
            .evidence
            .push("CFB allocation tables and directory parsed");
        if is_installer {
            archive.status = Status::Partial;
            archive.detail = Some("structured storage extracted; installer tables and external media are not resolved".into());
        }
        let mut streams = Vec::new();
        for entry in compound.walk() {
            self.budget.check_time()?;
            self.budget.charge_entry()?;
            if entry.is_stream() {
                streams.push((entry.path().to_owned(), entry.len()));
            }
        }
        for (path, size) in streams {
            let mut finding = Finding::new(id, "cfb-stream", range.offset);
            finding.container_offset = Some(range.offset);
            finding.name = Some(if is_installer {
                msi_path(&path)
            } else {
                path.to_string_lossy().into_owned()
            });
            let result = (|| {
                let mut stream = compound.open_stream(&path).map_err(classify)?;
                let output =
                    codec::capture(self.directory, &mut self.budget, Some(size), |buffer| {
                        stream.read(buffer).map_err(classify)
                    })?;
                finding.output = Some(self.store(id, output)?);
                finding.evidence.push("CFB stream length verified");
                Ok(())
            })();
            if let Err(error) = result {
                let stop = matches!(error, Problem::Limited(reason) if reason != crate::OUTPUT_FILE_COUNT_LIMIT);
                finding.failed(error)?;
                self.report.findings[container].status = Status::Partial;
                self.report.findings.push(finding);
                if stop {
                    break;
                }
                continue;
            }
            self.report.findings.push(finding);
        }
        Ok(())
    }
}

fn classify(error: io::Error) -> Problem {
    if error.kind() == io::ErrorKind::Other {
        let reason = error.to_string();
        return match reason.as_str() {
            "decoder input byte budget" => Problem::Limited("decoder input byte budget"),
            "time budget" => Problem::Limited("time budget"),
            _ => invalid(reason),
        };
    }
    match error.kind() {
        io::ErrorKind::InvalidData
        | io::ErrorKind::InvalidInput
        | io::ErrorKind::UnexpectedEof
        | io::ErrorKind::NotFound => invalid(error.to_string()),
        _ => Problem::Io(error),
    }
}

fn msi_path(path: &Path) -> String {
    const ALPHABET: &[u8; 64] = b"0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz._";
    path.to_string_lossy()
        .chars()
        .flat_map(|character| {
            let code = character as usize;
            match code {
                0x3800..=0x47ff => {
                    let pair = code - 0x3800;
                    [
                        Some(ALPHABET[pair & 63] as char),
                        Some(ALPHABET[pair >> 6] as char),
                    ]
                }
                0x4800..=0x483f => [Some(ALPHABET[code - 0x4800] as char), None],
                0x4840 => [None, None],
                _ => [Some(character), None],
            }
            .into_iter()
            .flatten()
        })
        .collect()
}
