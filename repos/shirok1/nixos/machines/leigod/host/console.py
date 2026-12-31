#!/usr/bin/python3
"""Run a command through the guest's root serial console, without SSH.

The socket lives in the owner's private VM state directory. --stdin supplies
a local file to the command.
"""

import argparse
import base64
import fcntl
import re
import secrets
import socket
import sys
import time
from pathlib import Path


def run(path, command, stdin=None, timeout=60):
    token = secrets.token_hex(12)
    ready, begin, end = (f"{name}_{token}" for name in ("READY", "BEGIN", "END"))
    script = f"/tmp/console-{token}.sh"
    input_file = f"/tmp/console-{token}.stdin"
    body = command + "\n"
    if stdin is not None:
        encoded = base64.encodebytes(stdin).decode()
        body = (
            f"base64 -d > {input_file} <<'INPUT_{token}'\n"
            f"{encoded}INPUT_{token}\n"
            f"(\n{command}\n) < {input_file}\n"
        )
    body = "export SYSTEMD_PAGER=cat PAGER=cat TERM=dumb\n" + body
    encoded = base64.encodebytes(body.encode()).decode()
    deadline = time.monotonic() + timeout

    with (
        open(str(path) + ".lock", "w") as lock,
        socket.socket(socket.AF_UNIX) as stream,
    ):
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)

        def set_remaining_timeout():
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                raise TimeoutError("serial command timed out; it may still be running")
            stream.settimeout(remaining)

        def send(text):
            set_remaining_timeout()
            stream.sendall(text.encode())

        def receive(pattern):
            data = b""
            while True:
                set_remaining_timeout()
                part = stream.recv(65536)
                if not part:
                    raise ConnectionError(
                        "serial console closed before command completed"
                    )
                data += part
                match = re.search(pattern, data)
                if match:
                    return data, match

        set_remaining_timeout()
        stream.connect(str(path))
        send(f"\rstty -echo; printf '\\n{ready}\\n'\r")
        receive(rb"\r?\n" + ready.encode() + rb"\r?\n")
        # Wrapped base64 keeps each canonical TTY input line below its size limit.
        send(
            f"base64 -d > {script} <<'SCRIPT_{token}'\n"
            f"{encoded}SCRIPT_{token}\n"
            f"printf '\\n{begin}\\n'; /bin/sh {script}; result=$?; "
            f"rm -f {script} {input_file}; stty echo; "
            f"printf '\\n{end}:%s\\n' \"$result\"\n"
        )
        data, match = receive(rb"\r?\n" + end.encode() + rb":([0-9]+)\r?\n")
        data = data[: match.start()].replace(b"\r\n", b"\n")
        _, marker, output = data.partition(begin.encode() + b"\n")
        if not marker:
            raise RuntimeError("serial console did not return the command start marker")
        return output, int(match[1])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--socket",
        type=Path,
        default=Path("/var/lib/microvms/leigod/console.sock"),
    )
    parser.add_argument("--stdin", type=Path)
    parser.add_argument("--timeout", type=float, default=60)
    parser.add_argument("command")
    args = parser.parse_args()
    stdin = None
    if args.stdin == Path("-"):
        stdin = sys.stdin.buffer.read()
    elif args.stdin:
        stdin = args.stdin.read_bytes()
    output, status = run(args.socket, args.command, stdin, args.timeout)
    sys.stdout.buffer.write(output)
    sys.exit(status)
