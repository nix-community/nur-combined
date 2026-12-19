use std::collections::HashMap;
use std::fs::File;
use std::io::{self, Read};

use crate::{
    Budget, Engine, Finding, Problem, Span, Status, invalid, le32, range, sandbox, squashfs,
};

pub(crate) const NSIS_MAGIC: &[u8; 16] = b"\xef\xbe\xad\xdeNullsoftInst";

#[derive(Clone, Copy)]
pub(crate) enum Format {
    Squashfs,
    Nsis,
}

impl Format {
    fn interface(self) -> (&'static str, &'static str, &'static str) {
        match self {
            Self::Squashfs => ("squashfs", "squashfs-entry", "-tSquashFS"),
            Self::Nsis => ("nsis", "nsis-entry", "-tNsis"),
        }
    }
}

impl Engine<'_> {
    pub(crate) fn extract_seven_cli(
        &mut self,
        source: usize,
        input: &mut File,
        size: u64,
        offset: u64,
        format: Format,
    ) -> io::Result<()> {
        let (name, entry_name, type_flag) = format.interface();
        let mut parent = Finding::new(source, name, offset);
        let result = (|| {
            let region = Span {
                offset,
                length: size - offset,
            };
            let span = match format {
                Format::Squashfs => {
                    let span = squashfs::probe(input, region, &mut self.budget)?;
                    parent
                        .evidence
                        .push("SquashFS superblock and table ranges checked");
                    span
                }
                Format::Nsis => {
                    let span = nsis(input, region, &mut self.budget)?;
                    parent
                        .evidence
                        .push("NSIS first header flags and archive extent checked");
                    span
                }
            };
            parent.span = Some(span);
            if self.report.options.native_only {
                return Err(Problem::Unsupported(
                    "container extraction requires sandboxed 7-Zip".into(),
                ));
            }
            let archive = sandbox::Input::stage(input, span, self.directory, &mut self.budget)?;
            let listing = sandbox::run(
                &archive,
                "7z",
                &["l", type_flag, "-slt", "-ba", "-sccUTF-8", "--", "/input"],
                4 * 1024 * 1024,
                self.directory,
                &mut self.budget,
            )?;
            let listing = String::from_utf8(listing.bytes()?)
                .map_err(|_| invalid("invalid 7-Zip listing encoding"))?;
            Ok((archive, listing))
        })();
        let (archive, listing) = match result {
            Ok(result) => result,
            Err(error) => {
                parent.failed(error)?;
                self.report.findings.push(parent);
                return Ok(());
            }
        };
        let index = self.report.findings.len();
        self.report.findings.push(parent);
        let mut names = HashMap::new();
        let mut entries = Vec::new();
        for record in listing
            .trim_end_matches('\n')
            .split("\n\n")
            .filter(|record| !record.is_empty())
        {
            if let Err(error) = self.budget.charge_entry() {
                entries.push(Err(error));
                break;
            }
            match entry(record, format) {
                Ok(Some((name, length))) => {
                    *names.entry(name).or_insert(0usize) += 1;
                    entries.push(Ok((name, length)));
                }
                Ok(None) => (),
                Err(error) => entries.push(Err(error)),
            }
        }
        for entry in entries {
            let mut child = Finding::new(source, entry_name, offset);
            child.container_offset = Some(offset);
            let result = (|| {
                let (path, length) = entry?;
                child.name = Some(path.to_owned());
                if names[path] != 1 {
                    return Err(invalid("duplicate archive path"));
                }
                let limit = length.map_or(u64::MAX, |value| value.saturating_add(1));
                let output = sandbox::run(
                    &archive,
                    "7z",
                    &[
                        "x",
                        type_flag,
                        "-so",
                        "-spd",
                        "-sccUTF-8",
                        "--",
                        "/input",
                        path,
                    ],
                    limit,
                    self.directory,
                    &mut self.budget,
                )?;
                if length.is_some_and(|expected| expected != output.length) {
                    return Err(invalid("archive output size differs from listed size"));
                }
                child.output = Some(self.store(source, output.output(&self.budget)?)?);
                child.evidence.push(if length.is_some() {
                    "sandboxed archive decoder finished and entry size checked"
                } else {
                    "sandboxed archive decoder finished the selected entry"
                });
                Ok(())
            })();
            if let Err(error) = result {
                let stop = matches!(error, Problem::Limited(_) | Problem::Unsupported(_));
                child.failed(error)?;
                self.report.findings[index].status = Status::Partial;
                self.report.findings.push(child);
                if stop {
                    break;
                }
            } else {
                self.report.findings.push(child);
            }
        }
        Ok(())
    }
}

fn entry(record: &str, format: Format) -> Result<Option<(&str, Option<u64>)>, Problem> {
    let mut path = None;
    let mut mode = None;
    let mut size = None;
    let mut folder = None;
    for line in record.lines() {
        let (key, value) = line
            .split_once(" = ")
            .ok_or_else(|| invalid("invalid 7-Zip listing record"))?;
        let slot = match key {
            "Path" => &mut path,
            "Mode" => &mut mode,
            "Size" => &mut size,
            "Folder" => &mut folder,
            _ => continue,
        };
        if slot.replace(value).is_some() {
            return Err(invalid("ambiguous 7-Zip listing record"));
        }
    }
    if folder == Some("+")
        || matches!(format, Format::Squashfs)
            && !mode
                .ok_or_else(|| invalid("missing SquashFS inode mode"))?
                .starts_with('-')
    {
        return Ok(None);
    }
    let path = path
        .filter(|path| {
            !path.is_empty() && !path.starts_with(['@', '/']) && !path.chars().any(char::is_control)
        })
        .ok_or_else(|| invalid("invalid archive member selector"))?;
    let size = match size {
        Some("") if matches!(format, Format::Nsis) => None,
        Some(value) => Some(
            value
                .parse()
                .map_err(|_| invalid("invalid archive member size"))?,
        ),
        None => return Err(invalid("missing archive member size")),
    };
    Ok(Some((path, size)))
}

fn nsis(file: &mut File, region: Span, budget: &mut Budget) -> Result<Span, Problem> {
    let mut reader = range::Reader::new(file, region, budget);
    let mut header = [0; 28];
    let result = reader.read_exact(&mut header);
    if let Some(reason) = reader.finish(budget) {
        return Err(Problem::Limited(reason));
    }
    result?;
    let length = u64::from(le32(&header, 24));
    let header_size = le32(&header, 20);
    if &header[4..20] != NSIS_MAGIC
        || le32(&header, 0) & !0x0f != 0
        || !(29..=region.length).contains(&length)
        || header_size == 0
    {
        return Err(invalid("invalid NSIS header or archive extent"));
    }
    if header_size > 64 * 1024 * 1024 {
        return Err(Problem::Limited("NSIS decoded header size"));
    }
    Ok(Span {
        offset: region.offset,
        length,
    })
}
