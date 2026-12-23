use std::fs::File;
use std::io::{self, Read, Write};
use std::process::{Command, Stdio};
use std::time::Duration;

use serde::Deserialize;

use crate::{Engine, Finding, Problem, Span, Status, StegoInfo, archive, stego};

const MAX_INPUT: u64 = 8 * 1024 * 1024;
const MAX_LOG: u64 = 4 * 1024 * 1024;

#[derive(Deserialize)]
struct Entry {
    #[serde(rename = "Analysis")]
    analysis: Analysis,
}

#[derive(Deserialize)]
struct Analysis {
    file_map: Vec<Hit>,
}

#[derive(Deserialize)]
struct Hit {
    offset: u64,
    size: u64,
    name: String,
    description: String,
}

impl Engine<'_> {
    pub(crate) fn binwalk_input(&mut self, input: &mut File, size: u64) -> io::Result<()> {
        let span = Span {
            offset: 0,
            length: size.min(MAX_INPUT),
        };
        let result = (|| {
            if span.length < size {
                self.note_limit(0, "Binwalk scans the first 8 MiB");
            }
            let bytes = archive::archive_bytes(input, span, &mut self.budget)?;
            self.inspect_binwalk(&bytes, None)
        })();
        if let Err(error) = result {
            let mut finding = Finding::new(0, "binwalk", 0);
            finding.failed(error)?;
            self.report.findings.push(finding);
        }
        Ok(())
    }

    pub(crate) fn inspect_binwalk(
        &mut self,
        bytes: &[u8],
        carrier: Option<(Span, StegoInfo)>,
    ) -> Result<(), Problem> {
        if bytes.is_empty() {
            return Ok(());
        }
        let bytes = &bytes[..bytes.len().min(MAX_INPUT as usize)];
        stego::charge_view(&mut self.budget, bytes)?;
        let scratch = tempfile::tempdir()?;
        let source = scratch.path().join("input.bin");
        let log = scratch.path().join("results.json");
        File::create(&source)?.write_all(bytes)?;
        let mut child = match Command::new("binwalk")
            .args(["--quiet", "--search-all", "--threads", "1", "--log"])
            .arg(&log)
            .arg(&source)
            .current_dir(scratch.path())
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn()
        {
            Ok(child) => child,
            Err(error) if error.kind() == io::ErrorKind::NotFound => {
                let mut finding = Finding::new(0, "binwalk", 0);
                finding.status = Status::Unsupported;
                finding.detail = Some("Binwalk 3 executable is missing from PATH".into());
                if !self
                    .report
                    .findings
                    .iter()
                    .any(|f| f.format == "binwalk" && f.detail == finding.detail)
                {
                    self.report.findings.push(finding);
                }
                return Ok(());
            }
            Err(error) => return Err(error.into()),
        };
        let started = std::time::Instant::now();
        let status = loop {
            let exceeded = if started.elapsed() >= Duration::from_secs(10)
                || self.budget.check_time().is_err()
            {
                Some("Binwalk time budget")
            } else if std::fs::metadata(&log).is_ok_and(|info| info.len() > MAX_LOG) {
                Some("Binwalk JSON log size")
            } else {
                None
            };
            if let Some(reason) = exceeded {
                let _ = child.kill();
                let _ = child.wait();
                return Err(Problem::Limited(reason));
            }
            if let Some(status) = child.try_wait()? {
                break status;
            }
            std::thread::sleep(Duration::from_millis(15));
        };
        if !status.success() {
            return Err(Problem::Unsupported(format!(
                "Binwalk 3 scan failed ({status})"
            )));
        }
        let log = File::open(log).map_err(|error| {
            Problem::Unsupported(format!("Binwalk 3 did not produce a JSON log ({error})"))
        })?;
        let entries: Vec<Entry> = serde_json::from_reader(log.take(MAX_LOG)).map_err(|error| {
            Problem::Unsupported(format!("invalid Binwalk 3 JSON log ({error})"))
        })?;
        for hit in entries
            .into_iter()
            .flat_map(|entry| entry.analysis.file_map)
        {
            if hit.offset >= bytes.len() as u64 {
                continue;
            }
            self.budget.charge_candidate()?;
            let mut finding = Finding::new(0, "binwalk", hit.offset);
            finding.status = Status::Heuristic;
            finding.name = Some(hit.name.chars().take(80).collect());
            finding.detail = Some(
                hit.description
                    .chars()
                    .filter(|c| !c.is_control())
                    .take(256)
                    .collect(),
            );
            finding.evidence.push("Binwalk 3 signature observation");
            let length =
                (hit.size > 0 && hit.size <= bytes.len() as u64 - hit.offset).then_some(hit.size);
            if let Some((span, mut transform)) = carrier {
                finding.offset = span.offset;
                finding.span = Some(span);
                transform.derived_offset = Some(hit.offset as usize);
                transform.derived_length = length.map(|size| size as usize);
                finding.stego = Some(transform);
            } else if let Some(length) = length {
                finding.span = Some(Span {
                    offset: hit.offset,
                    length,
                });
            }
            self.report.findings.push(finding);
        }
        Ok(())
    }
}
