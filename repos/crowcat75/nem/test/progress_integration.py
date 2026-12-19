"""Exercise real nix eval under a PTY and optionally benchmark four CLI modes."""

import argparse
from dataclasses import dataclass
import errno
import fcntl
import json
import os
from pathlib import Path
import pty
import re
import select
import signal
import struct
import subprocess
import tempfile
import termios
import time

TRACE = re.compile(rb"(\d+) trace events .*? (\d+) trace bytes")
CSI = re.compile(rb"\x1b\[[0-?]*[ -/]*[@-~]")

RECURSION = "let f = n: if n == 0 then 1 else f (n - 1); in [ (f 2) (f 1) ]"
WORKLOAD = """
let visit = n: if n == 0 then 1 else visit (n - 1) + visit (n - 1);
in visit {depth}
"""


@dataclass
class Run:
    status: int
    stdout: bytes
    terminal: bytes
    wall: float
    usage: object

    def trace(self):
        match = TRACE.search(self.terminal)
        return tuple(map(int, match.groups())) if match else (0, 0)


def on_terminal(command, *, env=None, interrupt_on=None):
    environment = {**os.environ, **(env or {}), "TERM": "xterm-256color", "NO_COLOR": "1"}
    with tempfile.TemporaryFile() as stdout:
        start = time.monotonic()
        pid, master = pty.fork()
        if pid == 0:
            try:
                signal.signal(signal.SIGINT, signal.SIG_DFL)
                fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", 38, 126, 0, 0))
                os.dup2(stdout.fileno(), 1)
                os.execvpe(command[0], command, environment)
            except OSError as error:
                os.write(2, str(error).encode())
            os._exit(127)
        try:
            screen = bytearray()
            deadline = start + 120
            while True:
                if time.monotonic() > deadline:
                    raise TimeoutError(f"{command}; terminal tail={screen[-400:]!r}")
                if not select.select([master], [], [], 0.25)[0]:
                    continue
                try:
                    chunk = os.read(master, 65536)
                except OSError as error:
                    if error.errno != errno.EIO:
                        raise
                    break
                if not chunk:
                    break
                screen.extend(chunk)
                if interrupt_on and interrupt_on in screen:
                    os.write(master, b"\x03")
                    interrupt_on = None
                    deadline = time.monotonic() + 15
            _, status, usage = os.wait4(pid, 0)
        except BaseException:
            try:
                os.killpg(pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            os.waitpid(pid, 0)
            raise
        finally:
            os.close(master)
        stdout.seek(0)
        return Run(os.waitstatus_to_exitcode(status), stdout.read(), bytes(screen), time.monotonic() - start, usage)


def invoke(args, command, *options):
    return [*args.runner, command, *options]


def verify(args):
    nix = invoke(args, args.nix)
    nem = invoke(args, args.nem)
    dynamic = [*nem, "--progress", "dynamic"]
    trace_only = [*dynamic, "--no-graph"]
    native = [*nix, "eval"]
    run_dynamic = [*trace_only, "eval"]
    for fixture in [
        ("--json", "--expr", RECURSION),
        ("--raw", "--expr", '(x: x) "two words \\n"'),
        ("--expr", "(x: x + 1) 41"),
        ("--json", "--expr", 'builtins.tryEval ((x: builtins.throw x) "caught")'),
    ]:
        reference = subprocess.check_output([*native, *fixture])
        result = on_terminal([*run_dynamic, *fixture])
        assert result.status == 0 and result.stdout == reference, result
        assert result.trace()[0] > 0 and b"100.00%" in result.terminal, result
        assert b"@nix " not in result.terminal, result

    recursive = on_terminal([*run_dynamic, "--json", "--expr", RECURSION])
    native_trace = subprocess.run(
        [*native, "--log-format", "internal-json", "--option", "trace-function-calls", "true", "--json", "--expr", RECURSION],
        check=True, capture_output=True,
    )
    trace_lines = [line for line in native_trace.stderr.splitlines(keepends=True) if b'"function-trace ' in line]
    assert recursive.trace() == (len(trace_lines), sum(map(len, trace_lines))), recursive
    assert re.search(rb"Call Exit Ratio (\d+)/\1 100\.00%", recursive.terminal), recursive

    for mode in ("--cli", "--tui"):
        result = on_terminal([*trace_only, mode, "eval", "--json", "--expr", RECURSION])
        assert result.status == 0 and result.stdout == native_trace.stdout, result
        assert result.trace() == recursive.trace(), result
        error = on_terminal([*trace_only, mode, "eval", "--expr", '(x: builtins.throw x) "integration failure"'])
        assert error.status == 1 and b"integration failure" in error.terminal, error
        assert b"FAILED (exit 1)" in error.terminal and b"100.00%" in error.terminal, error
    print("PASS CLI/TUI byte-compatible JSON/raw and failure status; exact recursive call totals")

    literal = on_terminal([*run_dynamic, "--expr", "42"])
    assert literal.status == 0 and literal.trace() == (0, 0) and b"unmeasured" in literal.terminal, literal
    disabled = on_terminal([*run_dynamic, "--option", "trace-function-calls", "false", "--expr", "(x: x) 42"])
    assert disabled.status == 0 and disabled.trace() == (0, 0) and b"unmeasured" in disabled.terminal, disabled
    warming = "let v = (x: builtins.trace \"memo forced\" x) 21; in [ v v ]"
    memo = on_terminal([*run_dynamic, "--json", "--expr", warming])
    assert memo.status == 0 and json.loads(memo.stdout) == [21, 21], memo
    assert memo.terminal.count(b"trace: memo forced") == 1, memo
    print("PASS zero denominator, suppressed trace and in-process thunk memoization")

    with tempfile.TemporaryDirectory() as temp:
        path = Path(temp)
        profile = path / "eval.folded"
        # Keep tracing across multiple 250 ms redraws even on fast evaluators.
        exported = on_terminal([*trace_only, "--profile", str(profile), "eval", "--expr", WORKLOAD.format(depth=16)])
        assert exported.status == 0 and profile.read_bytes().strip(), exported
        assert exported.trace()[0] > 50000 and b"Dependency Graph" not in exported.terminal, exported
        assert exported.terminal.count(b"[nem] Call Exit Ratio [") >= 2, exported
        flake = path / "flake"
        flake.mkdir()
        (flake / "flake.nix").write_text(
            '{ outputs = { self }: { result = (x: builtins.trace "flake output forced" x) "cached value"; }; }\n'
        )
        subprocess.run(["git", "init", "-q", str(flake)], check=True)
        subprocess.run(["git", "-C", str(flake), "add", "flake.nix"], check=True)
        subprocess.run(
            ["git", "-C", str(flake), "-c", "user.name=NEM Test", "-c", "user.email=nem@example.invalid",
             "commit", "-qm", "Create cache fixture"], check=True,
        )
        revision = subprocess.check_output(["git", "-C", str(flake), "rev-parse", "HEAD"], text=True).strip()
        locked = f"git+file://{flake}?rev={revision}"
        attr = f"{locked}#result"
        cache_env = {"XDG_CACHE_HOME": str(path / "cache")}
        cold = on_terminal([*run_dynamic, "--raw", attr], env=cache_env)
        warm = on_terminal([*run_dynamic, "--raw", attr], env=cache_env)
        assert cold.status == warm.status == 0 and cold.stdout == warm.stdout == b"cached value", (cold, warm)
        assert list((path / "cache" / "nix").glob("eval-cache-*/*.sqlite")), (cold, warm)
        # A missing attribute can be answered by the persistent cache without loading the flake again.
        missing = [*run_dynamic, f"{locked}#missing"]
        miss = on_terminal(missing, env=cache_env)
        hit = on_terminal(missing, env={**cache_env, "NIX_ALLOW_EVAL": "0"})
        assert miss.status == hit.status == 1 and b"does not provide attribute" in hit.terminal, (miss, hit)
        assert hit.trace() == (0, 0) and b"unmeasured" in hit.terminal, hit
        print(f"PASS folded-stack export and high event volume ({exported.trace()[0]} records)")
        print(f"PASS persistent eval cache cold/warm (observed records {cold.trace()[0]}/{warm.trace()[0]})")

    for prefix in (nem, [*dynamic, "--plain"], dynamic):
        stdin_args = [*prefix, "eval", "--raw", "--file", "-"]
        result = subprocess.run(stdin_args, input=b'"from stdin"', capture_output=True, check=True)
        assert result.stdout == b"from stdin" and b"[nem]" not in result.stderr, result
    piped = subprocess.run([*dynamic, "eval", "--json", "--expr", RECURSION], capture_output=True, check=True)
    assert piped.stdout == native_trace.stdout and b"[nem]" not in piped.stderr, piped
    print("PASS non-TTY, plain, stdin and redirected stdout")

    long_eval = 'builtins.trace "interrupt-test ready" (let go = n: if n == 0 then 1 else go (n - 1) + go (n - 1); in go 19)'
    for mode in ("--cli", "--tui"):
        result = on_terminal([*trace_only, mode, "eval", "--expr", long_eval], interrupt_on=b"trace: interrupt-test ready")
        assert result.status in (130, -signal.SIGINT) and not result.stdout, result
        assert b"CANCELLED (exit 130)" in result.terminal, result
    print("PASS Ctrl+C in CLI and TUI")


def benchmark(args):
    common = ["eval", "--option", "eval-cache", "false", "--expr", WORKLOAD.format(depth=13)]
    modes = {
        "nix": invoke(args, args.nix, *common),
        "baseline": invoke(args, args.baseline, "--cli", *common),
        "dynamic": invoke(args, args.nem, "--cli", "--progress", "dynamic", "--no-graph", *common),
        "dynamic+folded": invoke(args, args.nem, "--cli", "--progress", "dynamic", *common),
    }
    reference = None
    environment = {"NEM_PROGRESS": "indeterminate", "NEM_UI": "cli"}
    for trial in range(args.trials):
        names = list(modes)
        for name in names[trial % len(names):] + names[:trial % len(names)]:
            result = on_terminal(modes[name], env=environment)
            assert result.status == 0, result
            reference = result.stdout if reference is None else reference
            assert result.stdout == reference, result
            events, trace_bytes = result.trace()
            assert (events > 0) == name.startswith("dynamic"), result
            assert (b"Dependency Graph" in result.terminal) == (name in ("baseline", "dynamic+folded")), result
            display = CSI.sub(b"", result.terminal)
            updates = len(re.findall(rb"\[nem\] (?:Evaluating|Call Exit Ratio) \[", display))
            print(json.dumps({
                "mode": name, "trial": trial + 1,
                "wall_s": round(result.wall, 3), "cpu_s": round(result.usage.ru_utime + result.usage.ru_stime, 3),
                "peak_rss_kib": result.usage.ru_maxrss, "trace_bytes": trace_bytes,
                "trace_events": events, "ui_redraws": updates, "ui_hz": round(updates / result.wall, 2),
            }), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--nem", default="nem")
    parser.add_argument("--nix", default="nix")
    parser.add_argument("--runner", action="append", default=[], help="Prefix the command, e.g. with a local Nix runtime wrapper")
    parser.add_argument("--baseline", help="Run the benchmark with this pre-change NEM executable")
    parser.add_argument("--trials", type=int, default=3)
    args = parser.parse_args()
    if args.baseline:
        benchmark(args)
    else:
        verify(args)


if __name__ == "__main__":
    main()
