use std::collections::BTreeMap;
use std::fs::File;
use std::io;

use serde::Deserialize;

use crate::{Budget, Engine, Finding, Problem, Span, Status, invalid, read_at, sandbox};

pub(crate) const MAGIC: &[u8] = b"%PDF-";

#[derive(Deserialize)]
struct Manifest {
    version: u32,
    attachments: BTreeMap<String, Attachment>,
}

#[derive(Deserialize)]
struct Attachment {
    preferredname: Option<String>,
}

impl Engine<'_> {
    pub(crate) fn extract_pdf(
        &mut self,
        id: usize,
        input: &mut File,
        size: u64,
        offset: u64,
    ) -> io::Result<()> {
        let mut finding = Finding::new(id, "pdf", offset);
        let limits = probe(input, size, offset, &mut self.budget);
        let result = limits.and_then(|span| {
            finding.span = Some(span);
            finding
                .evidence
                .push("PDF header and startxref/EOF trailer checked");
            if self.report.options.native_only {
                return Err(Problem::Unsupported(
                    "PDF attachments require the sandboxed qpdf decoder".into(),
                ));
            }
            let source = sandbox::Input::stage(input, span, self.directory, &mut self.budget)?;
            let report = sandbox::run(
                &source,
                "qpdf",
                &["--json", "--json-key=attachments", "/input"],
                2 * 1024 * 1024,
                self.directory,
                &mut self.budget,
            )?
            .bytes()?;
            let manifest: Manifest = serde_json::from_slice(&report)
                .map_err(|error| invalid(format!("invalid qpdf attachment manifest: {error}")))?;
            if manifest.version != 2 {
                return Err(Problem::Unsupported(
                    "qpdf JSON version other than 2".into(),
                ));
            }
            Ok((source, manifest))
        });
        let (source, manifest) = match result {
            Ok(result) => result,
            Err(error) => {
                finding.failed(error)?;
                self.report.findings.push(finding);
                return Ok(());
            }
        };
        finding
            .evidence
            .push("qpdf attachment name tree read in sandbox");
        let container = self.report.findings.len();
        self.report.findings.push(finding);
        for (key, item) in manifest.attachments {
            let mut finding = Finding::new(id, "pdf-attachment", offset);
            finding.container_offset = Some(offset);
            finding.name = Some(item.preferredname.unwrap_or_else(|| key.clone()));
            let result = (|| {
                self.budget.charge_entry()?;
                if key.contains('\0') {
                    return Err(Problem::Unsupported(
                        "PDF attachment key contains NUL".into(),
                    ));
                }
                let option = format!("--show-attachment={key}");
                let data = sandbox::run(
                    &source,
                    "qpdf",
                    &[&option, "/input"],
                    u64::MAX,
                    self.directory,
                    &mut self.budget,
                )?;
                let output = data.output(&self.budget)?;
                finding.output = Some(self.store(id, output)?);
                finding.evidence.push("qpdf embedded file stream decoded");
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

fn probe(input: &mut File, size: u64, offset: u64, budget: &mut Budget) -> Result<Span, Problem> {
    let available = size - offset;
    if available < 20 {
        return Err(invalid("truncated PDF file"));
    }
    let mut prefix = [0; 8];
    read_at(input, offset, &mut prefix)?;
    if !prefix.starts_with(MAGIC)
        || !matches!(prefix[5], b'1' | b'2')
        || prefix[6] != b'.'
        || !prefix[7].is_ascii_digit()
    {
        return Err(invalid("invalid PDF version"));
    }
    let tail_length = available.min(64 * 1024);
    budget.decoder_left = budget
        .decoder_left
        .checked_sub(tail_length)
        .ok_or(Problem::Limited("decoder input byte budget"))?;
    let base = size - tail_length;
    let mut tail = vec![0; tail_length as usize];
    read_at(input, base, &mut tail)?;
    for end in memchr::memmem::FinderRev::new(b"%%EOF").rfind_iter(&tail) {
        budget.check_time()?;
        let start = end.saturating_sub(64);
        let context = &tail[start..end];
        let Some(marker) = memchr::memmem::rfind(context, b"startxref") else {
            continue;
        };
        let xref = context[marker + 9..].trim_ascii();
        if xref.is_empty() || !xref.iter().all(u8::is_ascii_digit) {
            continue;
        }
        let xref = std::str::from_utf8(xref)
            .ok()
            .and_then(|value| value.parse::<u64>().ok());
        if !xref
            .is_some_and(|value| value >= 8 && value < (base - offset) + (start + marker) as u64)
        {
            continue;
        }
        let mut end = end + 5;
        if tail.get(end) == Some(&b'\r') {
            end += 1;
        }
        if tail.get(end) == Some(&b'\n') {
            end += 1;
        }
        return Ok(Span {
            offset,
            length: base - offset + end as u64,
        });
    }
    Err(invalid("no bounded PDF startxref/EOF trailer found"))
}
