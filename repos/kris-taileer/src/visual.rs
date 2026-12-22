use crate::{Engine, Finding, Problem, Span, Status, stego};
use std::io::{self, Read, Seek, Write};
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

type Rows = Vec<(String, String, String)>;

fn worker(bytes: &[u8], audio: Option<(u32, u16, u16)>, timeout: Duration) -> io::Result<Rows> {
    let mut input = tempfile::tempfile()?;
    input.write_all(bytes)?;
    input.rewind()?;
    let mut output = tempfile::tempfile()?;
    let executable = std::env::current_exe()?;
    let bundled = executable
        .parent()
        .map(|directory| {
            directory.join("visual").join(if cfg!(windows) {
                "visual.exe"
            } else {
                "visual"
            })
        })
        .filter(|path| path.is_file());
    let mut command = if let Some(bundled) = bundled {
        Command::new(bundled)
    } else {
        let python = std::env::var_os("UNPAXER_PYTHON").unwrap_or_else(|| {
            if cfg!(windows) {
                "python".into()
            } else {
                "python3".into()
            }
        });
        let mut command = Command::new(python);
        command.args(["-I", "-c", include_str!("visual.py")]);
        command
    };
    if let Some((rate, channels, bits)) = audio {
        command
            .arg("wave")
            .args([rate.to_string(), channels.to_string(), bits.to_string()]);
    } else {
        command.arg("image");
    }
    let mut child = command
        .stdin(input)
        .stdout(output.try_clone()?)
        .stderr(Stdio::null())
        .env("OMP_THREAD_LIMIT", "1")
        .env("OPENBLAS_NUM_THREADS", "1")
        .spawn()?;
    let start = Instant::now();
    loop {
        if let Some(status) = child.try_wait()? {
            if !status.success() {
                return Err(io::Error::other(
                    "visual worker failed, check Python 3, NumPy and Pillow",
                ));
            }
            break;
        }
        if start.elapsed() >= timeout {
            let _ = child.kill();
            let _ = child.wait();
            return Err(io::ErrorKind::TimedOut.into());
        }
        std::thread::sleep(Duration::from_millis(10));
    }
    output.rewind()?;
    Ok(serde_json::from_reader(output.take(32768))?)
}

impl Engine<'_> {
    pub(crate) fn visual(
        &mut self,
        id: usize,
        span: Span,
        bytes: &[u8],
        audio: Option<(u32, u16, u16)>,
    ) -> Result<(), Problem> {
        if self.report.options.native_only
            || bytes.len() > 8 * 1024 * 1024
            || self.visual_calls >= 32
        {
            return Ok(());
        }
        self.budget.check_time()?;
        self.visual_calls += 1;
        let timeout = self
            .budget
            .duration
            .saturating_sub(self.budget.started.elapsed())
            .min(Duration::from_secs(12));
        let rows = match worker(bytes, audio, timeout) {
            Ok(rows) => rows,
            Err(error) => {
                if error.kind() == io::ErrorKind::NotFound {
                    self.visual_calls = 32;
                }
                vec![(
                    "warning".into(),
                    String::new(),
                    format!("optional visual analysis: {error}"),
                )]
            }
        };
        let mut tokens: std::collections::HashSet<String> = self
            .report
            .findings
            .iter()
            .filter(|f| f.source == id && f.span == Some(span) && f.format == "stego-token")
            .filter_map(|f| f.detail.clone())
            .collect();
        for (method, value, detail) in rows.into_iter().take(16) {
            let format = match method.as_str() {
                "pixel-lsb" => "pixel-lsb",
                "image-ocr" => "image-ocr",
                "contrast-ocr" => "contrast-ocr",
                "spectrogram-ocr" => "spectrogram-ocr",
                "wave-morse" => "wave-morse",
                "warning" => "visual-analysis",
                _ => continue,
            };
            let mut finding = Finding::new(id, format, span.offset);
            finding.span = Some(span);
            if format == "visual-analysis" {
                if self
                    .report
                    .findings
                    .iter()
                    .any(|f| f.format == format && f.detail.as_ref() == Some(&detail))
                {
                    continue;
                }
                finding.status = Status::Unsupported;
                finding.detail = Some(detail);
            } else {
                if format == "wave-morse" {
                    if !(4..=512).contains(&value.len())
                        || !value
                            .bytes()
                            .all(|b| b.is_ascii_uppercase() || b.is_ascii_digit() || b == b' ')
                    {
                        continue;
                    }
                } else if stego::braced_token(value.as_bytes()) != Some(0..value.len()) {
                    continue;
                }
                if format == "pixel-lsb" && (tokens.len() >= 4 || !tokens.insert(value.clone())) {
                    continue;
                }
                self.budget.charge_candidate()?;
                finding.output = Some(self.emit_bytes(id, value.as_bytes(), "txt")?);
                finding.status = Status::Heuristic;
                finding.detail = Some(format!("{value} ({detail})"));
                finding
                    .evidence
                    .push("candidate transcription, verify against the source");
            }
            self.report.findings.push(finding);
        }
        Ok(())
    }
}
