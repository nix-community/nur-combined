use std::fs::File;
use std::path::Path;

use crate::codec::Output;
use crate::executable::Kind;
use crate::{Budget, Problem};

#[cfg(not(target_os = "linux"))]
pub(crate) fn decode(
    _input: &mut File,
    _size: u64,
    _kind: Kind,
    _directory: &Path,
    _budget: &mut Budget,
) -> Result<Output, Problem> {
    Err(Problem::Unsupported(
        "UPX decoder requires the Linux Bubblewrap backend".into(),
    ))
}

#[cfg(target_os = "linux")]
pub(crate) use linux::decode;

#[cfg(target_os = "linux")]
mod linux {
    use super::*;
    use std::env;
    use std::fs;
    use std::io::{self, Read, Seek, SeekFrom, Write};
    use std::os::unix::{fs::PermissionsExt, process::ExitStatusExt};
    use std::path::PathBuf;
    use std::process::{Child, Command, ExitStatus, Stdio};
    use std::time::Duration;

    use sha2::{Digest, Sha256};
    use tempfile::NamedTempFile;

    use crate::{executable, invalid, scan};

    const BLOCK: usize = 64 * 1024;
    const ADDRESS_SPACE_LIMIT: u64 = 512 * 1024 * 1024;
    const POLL_INTERVAL: Duration = Duration::from_millis(5);

    pub(crate) fn decode(
        input: &mut File,
        size: u64,
        kind: Kind,
        directory: &Path,
        budget: &mut Budget,
    ) -> Result<Output, Problem> {
        budget.check_time()?;
        if size > budget.decoder_left {
            return Err(Problem::Limited("decoder input byte budget"));
        }
        let output_limit = budget.output_left.min(i64::MAX as u64);
        if output_limit == 0 {
            return Err(Problem::Limited("decompressed byte budget"));
        }
        let upx = required_tool("upx")?;
        let sandbox = required_tool("bwrap")?;
        let prlimit = required_tool("prlimit")?;
        let directory = directory.canonicalize()?;

        let source = stage_input(input, size, &directory, budget)?;
        let mut result = NamedTempFile::new_in(directory)?;
        let mut command = Command::new(prlimit);
        command
            .env_clear()
            .arg(format!("--fsize={output_limit}"))
            .arg(format!("--as={ADDRESS_SPACE_LIMIT}"))
            .arg("--")
            .arg(sandbox)
            .args([
                "--unshare-all",
                "--unshare-user",
                "--disable-userns",
                "--cap-drop",
                "ALL",
                "--die-with-parent",
                "--new-session",
                "--clearenv",
                "--chdir",
                "/",
            ]);
        for lib in [
            "/lib",
            "/lib32",
            "/lib64",
            "/usr/lib",
            "/usr/lib32",
            "/usr/lib64",
        ] {
            command.args(["--ro-bind-try", lib, lib]);
        }
        let mut child = command
            .arg("--ro-bind")
            .arg(upx)
            .arg("/upx")
            .arg("--ro-bind")
            .arg(source.path())
            .arg("/input")
            .arg("--bind")
            .arg(result.path())
            .arg("/result")
            .args([
                "--remount-ro",
                "/",
                "--",
                "/upx",
                "-d",
                "-qq",
                "-f",
                "-o",
                "/result",
                "/input",
            ])
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::piped())
            .spawn()?;
        let status = wait(&mut child, budget);
        let result_size = result.as_file().metadata()?.len();
        budget.output_left = budget.output_left.saturating_sub(result_size);

        let status = status?;
        if !status.success() {
            return Err(failure(&mut child, status, result_size, output_limit)?);
        }
        if result_size > output_limit {
            return Err(Problem::Limited("decompressed byte budget"));
        }

        let file = result.as_file_mut();
        let prefix = scan::prefix(file, result_size)?;
        let executable = executable::probe(file, result_size, &prefix, budget)?;
        if !executable.is_some_and(|output| output.kind == kind) {
            return Err(invalid(
                "UPX returned an incompatible or invalid executable",
            ));
        }
        file.seek(SeekFrom::Start(0))?;
        let mut hash = Sha256::new();
        read_blocks(file, result_size, budget, |bytes, _| {
            hash.update(bytes);
            Ok(())
        })?;

        Ok(Output {
            file: result,
            size: result_size,
            sha256: format!("{:x}", hash.finalize()),
        })
    }

    fn required_tool(name: &str) -> Result<PathBuf, Problem> {
        let path = env::var_os("PATH").unwrap_or_default();
        env::split_paths(&path)
            .map(|directory| directory.join(name))
            .filter(|path| {
                fs::metadata(path)
                    .is_ok_and(|meta| meta.is_file() && meta.permissions().mode() & 0o111 != 0)
            })
            .find_map(|path| path.canonicalize().ok())
            .ok_or_else(|| Problem::Unsupported(format!("UPX backend requires {name} on PATH")))
    }

    fn stage_input(
        input: &mut File,
        size: u64,
        directory: &Path,
        budget: &mut Budget,
    ) -> Result<NamedTempFile, Problem> {
        let mut staged = NamedTempFile::new_in(directory)?;
        input.seek(SeekFrom::Start(0))?;
        read_blocks(input, size, budget, |bytes, budget| {
            budget.decoder_left -= bytes.len() as u64;
            staged.as_file_mut().write_all(bytes)?;
            Ok(())
        })?;
        Ok(staged)
    }

    fn read_blocks(
        input: &mut File,
        mut remaining: u64,
        budget: &mut Budget,
        mut consume: impl FnMut(&[u8], &mut Budget) -> Result<(), Problem>,
    ) -> Result<(), Problem> {
        let mut block = [0; BLOCK];
        while remaining > 0 {
            budget.check_time()?;
            let count = remaining.min(BLOCK as u64) as usize;
            input.read_exact(&mut block[..count])?;
            consume(&block[..count], budget)?;
            remaining -= count as u64;
        }
        Ok(())
    }

    fn wait(child: &mut Child, budget: &Budget) -> Result<ExitStatus, Problem> {
        let result = loop {
            match child.try_wait() {
                Ok(Some(status)) => return Ok(status),
                Ok(None) => {}
                Err(error) => break Err(error.into()),
            }
            let remaining = budget.duration.saturating_sub(budget.started.elapsed());
            if remaining.is_zero() {
                break Err(Problem::Limited("time budget"));
            }
            std::thread::sleep(remaining.min(POLL_INTERVAL));
        };
        let _ = child.kill();
        let _ = child.wait();
        result
    }

    fn failure(
        child: &mut Child,
        status: ExitStatus,
        written: u64,
        output_limit: u64,
    ) -> io::Result<Problem> {
        let mut stderr = Vec::new();
        if let Some(stderr_pipe) = child.stderr.take() {
            stderr_pipe.take(512).read_to_end(&mut stderr)?;
        }
        let stderr = String::from_utf8_lossy(&stderr);
        let detail: String = stderr
            .chars()
            .map(|ch| if ch.is_control() { ' ' } else { ch })
            .collect();
        let detail = detail.trim();
        if status.signal() == Some(libc::SIGXFSZ)
            || status.code() == Some(128 + libc::SIGXFSZ)
            || written == output_limit
            || detail.contains("File too large")
        {
            return Ok(Problem::Limited("decompressed byte budget"));
        }
        if detail.starts_with("bwrap:") || detail.starts_with("prlimit:") {
            return Ok(Problem::Unsupported(format!(
                "UPX sandbox unavailable ({detail})"
            )));
        }
        if detail.is_empty() {
            return Ok(invalid(format!("UPX decoder exited with {status}")));
        }
        Ok(invalid(format!("UPX decoder failed ({detail})")))
    }
}
