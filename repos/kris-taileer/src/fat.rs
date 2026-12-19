use std::fs::File;
use std::io::{self, Read};

use crate::{Engine, Finding, Problem, Span, Status, codec, invalid, le16, le32, range, read_at};

const DIRECTORY_DEPTH: usize = 64;

impl Engine<'_> {
    pub(crate) fn extract_fat(
        &mut self,
        id: usize,
        input: &mut File,
        region: Span,
        parent: Option<u64>,
    ) -> io::Result<()> {
        let Some(span) = probe(input, region)? else {
            return Ok(());
        };
        let mut finding = Finding::new(id, "fat", span.offset);
        finding.span = Some(span);
        finding.container_offset = parent;
        if let Err(error) = self.budget.charge_candidate() {
            finding.failed(error)?;
            self.report.findings.push(finding);
            return Ok(());
        }
        let index = self.report.findings.len();
        self.report.findings.push(finding);
        let mut reader = range::Reader::new(input, span, &self.budget);
        let result = self.walk_fat(id, span, index, &mut reader);
        let limit = reader.finish(&mut self.budget);
        if let Err(error) = limit.map_or(result, |reason| Err(Problem::Limited(reason))) {
            self.report.findings[index].failed(error)?;
            if self.report.findings[index + 1..]
                .iter()
                .any(|entry| entry.output.is_some())
            {
                self.report.findings[index].status = Status::Partial;
            }
        }
        Ok(())
    }

    fn walk_fat(
        &mut self,
        id: usize,
        span: Span,
        index: usize,
        reader: &mut range::Reader<'_>,
    ) -> Result<(), Problem> {
        let filesystem =
            fatfs::FileSystem::new(reader, fatfs::FsOptions::new().update_accessed_date(false))
                .map_err(fat_error)?;
        let profile = match filesystem.fat_type() {
            fatfs::FatType::Fat12 => "fat12",
            fatfs::FatType::Fat16 => "fat16",
            fatfs::FatType::Fat32 => "fat32",
        };
        self.report.findings[index].profile = Some(profile);
        self.report.findings[index]
            .evidence
            .push("FAT boot parameters and volume extent checked");
        let mut directories = vec![(String::new(), filesystem.root_dir(), 0)];
        while let Some((parent, directory, depth)) = directories.pop() {
            for entry in directory.iter() {
                self.budget.check_time()?;
                let entry = entry.map_err(fat_error)?;
                let name = entry.file_name();
                if matches!(name.as_str(), "." | "..") {
                    continue;
                }
                self.budget.charge_entry()?;
                let path = if parent.is_empty() {
                    name
                } else {
                    format!("{parent}/{name}")
                };
                if entry.is_dir() && depth < DIRECTORY_DEPTH {
                    directories.push((path, entry.to_dir(), depth + 1));
                    continue;
                }
                let mut finding = Finding::new(id, "fat-entry", span.offset);
                finding.name = Some(path);
                finding.container_offset = Some(span.offset);
                if entry.is_dir() {
                    finding.failed(Problem::Limited("FAT directory depth"))?;
                    self.report.findings[index].status = Status::Partial;
                } else if entry.is_file() {
                    let result = (|| {
                        let mut file = entry.to_file();
                        let output = codec::capture(
                            self.directory,
                            &mut self.budget,
                            Some(entry.len()),
                            |buffer| file.read(buffer).map_err(fat_error),
                        )?;
                        finding.output = Some(self.store(id, output)?);
                        finding
                            .evidence
                            .push("FAT cluster chain read and file length checked");
                        Ok(())
                    })();
                    if let Err(error) = result {
                        let stop = matches!(error, Problem::Limited(reason) if reason != crate::OUTPUT_FILE_COUNT_LIMIT);
                        finding.failed(error)?;
                        self.report.findings[index].status = Status::Partial;
                        if stop {
                            self.report.findings.push(finding);
                            return Ok(());
                        }
                    }
                }
                self.report.findings.push(finding);
            }
        }
        Ok(())
    }
}

fn probe(input: &mut File, region: Span) -> io::Result<Option<Span>> {
    if region.length < 512 {
        return Ok(None);
    }
    let mut boot = [0; 512];
    read_at(input, region.offset, &mut boot)?;
    if !(boot[0] == 0xe9 || boot[0] == 0xeb && boot[2] == 0x90) || &boot[510..] != b"\x55\xaa" {
        return Ok(None);
    }
    let sector = u64::from(le16(&boot, 11));
    let cluster = boot[13];
    let reserved = u64::from(le16(&boot, 14));
    let fats = u64::from(boot[16]);
    let short_total = u64::from(le16(&boot, 19));
    let total = if short_total != 0 {
        short_total
    } else {
        u64::from(le32(&boot, 32))
    };
    let short_fat = u64::from(le16(&boot, 22));
    let fat_size = if short_fat != 0 {
        short_fat
    } else {
        u64::from(le32(&boot, 36))
    };
    if !matches!(sector, 512 | 1024 | 2048 | 4096)
        || !cluster.is_power_of_two()
        || cluster > 128
        || reserved == 0
        || !matches!(fats, 1 | 2)
        || fat_size == 0
        || reserved + fats * fat_size >= total
        || total * sector > region.length
    {
        return Ok(None);
    }
    Ok(Some(Span {
        offset: region.offset,
        length: total * sector,
    }))
}

fn fat_error(error: io::Error) -> Problem {
    match error.to_string().as_str() {
        "decoder input byte budget" => Problem::Limited("decoder input byte budget"),
        "time budget" => Problem::Limited("time budget"),
        _ => invalid(format!("FAT: {error}")),
    }
}
