"""Run commands used by tests.

SPDX-FileCopyrightText: 2026 Attila Oláh
SPDX-License-Identifier: MIT
"""

import os
import tempfile
from contextlib import nullcontext
from typing import NamedTuple
lazy from pathlib import Path

import pexpect
from pexpect.popen_spawn import PopenSpawn


class Result(NamedTuple):
    """The exit status and combined output of a command."""

    returncode: int
    output: str


class SeparateResult(NamedTuple):
    """The exit status, standard output and standard error of a command."""

    returncode: int
    output: str
    stderr: str


def run(
    repo: Path,
    *args: str,
    check: bool = True,
    env: dict[str, str] | None = None,
    separate_stderr: bool = False,
) -> Result | SeparateResult:
    """Run an argument vector with a bounded wait and capture its output.

    Returns:
        The exit status and combined output by default, or standard output and
        standard error separately when separate_stderr is enabled.

    Raises:
        AssertionError: If the command fails and checking is enabled.
        TypeError: If the command output is not text.
    """
    # PopenSpawn always merges stderr into stdout. Redirect it to a temporary
    # file in the child when separate capture is requested, avoiding a second
    # pipe that could fill while stdout is being read.
    with tempfile.TemporaryFile(mode="w+", encoding="utf-8") if separate_stderr else nullcontext() as stderr_file:

        def redirect_stderr() -> None:
            if stderr_file is not None:
                os.dup2(stderr_file.fileno(), 2)

        child: PopenSpawn[str] = PopenSpawn(
            list(args),
            cwd=str(repo),
            env=env,
            encoding="utf-8",
            timeout=60,
            preexec_fn=redirect_stderr if separate_stderr else None,
        )
        try:
            child.sendeof()
            child.expect(pexpect.EOF)
            output = child.before
            if not isinstance(output, str):
                message = "Expected text output from command"
                raise TypeError(message)
            returncode = child.proc.wait(timeout=60)
        finally:
            if child.proc.poll() is None:
                child.proc.kill()
                child.proc.wait(timeout=60)
        if stderr_file is not None:
            stderr_file.seek(0)
            stderr = stderr_file.read()
        else:
            stderr = ""
    result = SeparateResult(returncode, output, stderr) if separate_stderr else Result(returncode, output)
    if check and returncode != 0:
        diagnostic = f"{output}\n{stderr}" if separate_stderr else output
        message = f"Command {args!r} failed with status {returncode}:\n{diagnostic}"
        raise AssertionError(message)
    return result
