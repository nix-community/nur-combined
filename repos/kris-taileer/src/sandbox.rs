use std::fs::File;
use std::io::{Read, Seek, SeekFrom, Write};
use std::path::Path;

use sha2::{Digest, Sha256};
use tempfile::NamedTempFile;

use crate::{Budget, Problem, Span, codec, invalid};

pub(crate) struct Input {
    file: NamedTempFile,
    length: u64,
}

const BLOCK: usize = 64 * 1024;

impl Input {
    pub(crate) fn stage(
        source: &mut File,
        span: Span,
        directory: &Path,
        budget: &mut Budget,
    ) -> Result<Self, Problem> {
        if span.length > budget.decoder_left {
            return Err(Problem::Limited("decoder input byte budget"));
        }
        let mut file = NamedTempFile::new_in(directory)?;
        source.seek(SeekFrom::Start(span.offset))?;
        let mut buffer = [0; BLOCK];
        let mut remaining = span.length;
        while remaining != 0 {
            budget.check_time()?;
            let size = remaining.min(BLOCK as u64) as usize;
            source.read_exact(&mut buffer[..size])?;
            budget.decoder_left -= size as u64;
            file.write_all(&buffer[..size])?;
            remaining -= size as u64;
        }
        Ok(Self {
            file,
            length: span.length,
        })
    }
}

pub(crate) struct ResultFile {
    file: NamedTempFile,
    pub(crate) length: u64,
    pub(crate) warned: bool,
}

impl ResultFile {
    pub(crate) fn file_mut(&mut self) -> &mut File {
        self.file.as_file_mut()
    }

    pub(crate) fn bytes(mut self) -> Result<Vec<u8>, Problem> {
        let mut bytes = Vec::new();
        self.file.as_file_mut().read_to_end(&mut bytes)?;
        Ok(bytes)
    }

    pub(crate) fn output(mut self, budget: &Budget) -> Result<codec::Output, Problem> {
        let mut sha = Sha256::new();
        let mut block = [0; BLOCK];
        loop {
            budget.check_time()?;
            let size = self.file.as_file_mut().read(&mut block)?;
            if size == 0 {
                break;
            }
            sha.update(&block[..size]);
        }
        Ok(codec::Output {
            file: self.file,
            size: self.length,
            sha256: format!("{:x}", sha.finalize()),
        })
    }
}

pub(crate) fn run(
    input: &Input,
    tool: &str,
    args: &[&str],
    limit: u64,
    directory: &Path,
    budget: &mut Budget,
) -> Result<ResultFile, Problem> {
    run_inner(
        input,
        Invocation::Command(tool, args),
        limit,
        directory,
        budget,
    )
}

pub(crate) fn inno(
    input: &Input,
    directory: &Path,
    budget: &mut Budget,
) -> Result<ResultFile, Problem> {
    run_inner(input, Invocation::Inno, u64::MAX, directory, budget)
}

pub(crate) fn recover_filesystem(
    input: &Input,
    filesystem: &str,
    directory: &Path,
    budget: &mut Budget,
) -> Result<ResultFile, Problem> {
    run_inner(
        input,
        Invocation::Filesystem(filesystem),
        u64::MAX,
        directory,
        budget,
    )
}

#[cfg_attr(not(target_os = "linux"), allow(dead_code))]
enum Invocation<'a> {
    Command(&'a str, &'a [&'a str]),
    Inno,
    Filesystem(&'a str),
}

#[cfg(not(target_os = "linux"))]
fn run_inner(
    _input: &Input,
    _invocation: Invocation<'_>,
    _limit: u64,
    _directory: &Path,
    _budget: &mut Budget,
) -> Result<ResultFile, Problem> {
    Err(Problem::Unsupported(
        "external decoder requires the Linux Bubblewrap backend".into(),
    ))
}

#[cfg(target_os = "linux")]
fn run_inner(
    input: &Input,
    invocation: Invocation<'_>,
    limit: u64,
    directory: &Path,
    budget: &mut Budget,
) -> Result<ResultFile, Problem> {
    use std::env;
    use std::fs;
    use std::os::unix::fs::PermissionsExt;
    use std::os::unix::process::ExitStatusExt;
    use std::path::PathBuf;
    use std::process::{Command, Stdio};
    use std::time::Duration;

    fn resolve(name: &str) -> Result<PathBuf, Problem> {
        env::split_paths(&env::var_os("PATH").unwrap_or_default())
            .map(|directory| directory.join(name))
            .filter(|path| {
                fs::metadata(path)
                    .is_ok_and(|data| data.is_file() && data.permissions().mode() & 0o111 != 0)
            })
            .find_map(|path| path.canonicalize().ok())
            .ok_or_else(|| {
                Problem::Unsupported(format!("external decoder requires {name} on PATH"))
            })
    }

    budget.check_time()?;
    let tool = match invocation {
        Invocation::Command(tool, _) => tool,
        Invocation::Inno => "innoextract",
        Invocation::Filesystem(_) => "tsk_recover",
    };
    let decoder = resolve(tool)?;
    let bwrap = resolve("bwrap")?;
    let prlimit = resolve("prlimit")?;
    let limit = limit.min(budget.output_left);
    if limit == 0 {
        return Err(Problem::Limited("decompressed byte budget"));
    }
    budget.decoder_left = budget
        .decoder_left
        .checked_sub(input.length)
        .ok_or(Problem::Limited("decoder input byte budget"))?;
    let mut output = NamedTempFile::new_in(directory)?;
    let mut log = NamedTempFile::new_in(directory)?;
    let mut command = Command::new(prlimit);
    command
        .env_clear()
        .arg(format!("--fsize={limit}"))
        .args(["--as=1073741824", "--nofile=128", "--"])
        .arg(bwrap)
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
    command
        .args([
            "--ro-bind-try",
            "/bin/sh",
            "/bin/sh",
            "--dev",
            "/dev",
            "--ro-bind",
        ])
        .arg(decoder)
        .args(["/program", "--ro-bind"])
        .arg(input.file.path())
        .arg("/input");
    if !matches!(invocation, Invocation::Command(_, _)) {
        command
            .arg("--ro-bind")
            .arg(resolve("tar")?)
            .args(["/tar", "--size"])
            .arg(limit.clamp(4096, 256 * 1024 * 1024).to_string())
            .args(["--tmpfs", "/payload"]);
    }
    command.args(["--remount-ro", "/", "--"]);
    match invocation {
        Invocation::Command(_, args) => {
            command.arg("/program").args(args);
        }
        Invocation::Inno => {
            command.args([
                "/bin/sh", "-eu", "-c",
                "/program --extract --test --silent --no-extract-unknown --output-dir /payload -- /input >/dev/null\nexec /tar --format=pax -cf - -C /payload .",
            ]);
        }
        Invocation::Filesystem(name) => {
            command.args([
                "/bin/sh", "-eu", "-c",
                "/program -a -i raw -f \"$1\" /input /payload >/dev/null\nexec /tar --format=pax -cf - -C /payload .",
                "tsk_recover", name,
            ]);
        }
    }
    let mut child = command
        .stdin(Stdio::null())
        .stdout(output.reopen()?)
        .stderr(log.reopen()?)
        .spawn()?;
    let status = loop {
        match child.try_wait() {
            Ok(Some(status)) => break Ok(status),
            Err(error) => break Err(error.into()),
            Ok(None) => (),
        }
        if let Err(error) = budget.check_time() {
            break Err(error);
        }
        match log.as_file().metadata() {
            Ok(metadata) if metadata.len() > 64 * 1024 => {
                break Err(Problem::Limited("external decoder diagnostic budget"));
            }
            Err(error) => break Err(error.into()),
            _ => std::thread::sleep(Duration::from_millis(5)),
        }
    };
    if status.is_err() {
        let _ = child.kill();
        let _ = child.wait();
    }
    let length = output.as_file().metadata()?.len();
    budget.output_left = budget.output_left.saturating_sub(length);
    let status = status?;
    if !status.success() {
        if status.signal() == Some(libc::SIGXFSZ)
            || status.code() == Some(128 + libc::SIGXFSZ)
            || length == limit
        {
            return Err(Problem::Limited("external decoder output budget"));
        }
        let mut message = Vec::new();
        log.as_file_mut().take(512).read_to_end(&mut message)?;
        let detail: String = String::from_utf8_lossy(&message)
            .chars()
            .map(|character| {
                if character.is_control() {
                    ' '
                } else {
                    character
                }
            })
            .collect();
        if detail.starts_with("bwrap:") || detail.starts_with("prlimit:") {
            return Err(Problem::Unsupported(format!(
                "external decoder sandbox unavailable ({})",
                detail.trim()
            )));
        }
        return Err(invalid(format!(
            "{tool} exited with {status} ({})",
            detail.trim()
        )));
    }
    let diagnostics = log.as_file().metadata()?.len();
    if diagnostics > 64 * 1024 {
        return Err(Problem::Limited("external decoder diagnostic budget"));
    }
    output.as_file_mut().seek(SeekFrom::Start(0))?;
    Ok(ResultFile {
        file: output,
        length,
        warned: diagnostics != 0,
    })
}
