"""sievectl - machine-first ManageSieve client.

Results are JSON on stdout, except for `get`, which writes the raw script.
Errors are JSON on stderr. Exit codes: 0 success, 1 server rejected the
command, 2 usage or configuration error, 3 network or protocol failure.
"""

from __future__ import annotations

import argparse
import contextlib
import hashlib
import json
import logging
import os
import select
import socket
import ssl
import sys
from collections.abc import Callable
from pathlib import Path
from typing import Any, Protocol, cast

import managesieve

VERSION = "0.1.0"

OK = 0
REMOTE = 1
USAGE = 2
NETWORK = 3

SieveError = managesieve.MANAGESIEVE.error
SieveAbort = managesieve.MANAGESIEVE.abort

Payload = dict[str, object]


class Args(Protocol):
    host: str | None
    port: int
    user: str | None
    password_file: str | None
    tls: bool
    verify: bool
    timeout: float
    verbose: int
    command: str
    name: str
    file: str
    activate: bool
    if_changed: bool


class CliError(Exception):
    def __init__(
        self,
        message: str,
        *,
        kind: str = "remote",
        code: str | None = None,
        status: int = REMOTE,
    ) -> None:
        super().__init__(message)
        self.message: str = message
        self.kind: str = kind
        self.code: str | None = code
        self.status: int = status


def readable(sock: Any, timeout: float) -> bool:
    try:
        return bool(select.select([sock], [], [], timeout)[0])
    except (OSError, ValueError):
        return False


class Client(managesieve.MANAGESIEVE):
    def starttls(
        self,
        keyfile: str | None = None,
        certfile: str | None = None,
        verify: bool = True,
    ) -> tuple[str, object]:
        result, data = self._command(b"STARTTLS")
        if result != "OK":
            return result, data

        # Apache ManageSieve (Purelymail) sends the post-STARTTLS capability
        # block in cleartext before the handshake, and nothing after it.
        # Anything readable now is pre-handshake plaintext, because a
        # compliant server sends nothing until it receives ClientHello.
        early = None
        if (self.implementation or "").startswith("Apache ManageSieve"):
            pending = readable(self.sock, 0.5)
        else:
            pending = readable(self.sock, 0)
        if pending:
            result, data = self._get_response()
            if result != "OK":
                return result, data
            early = data

        context = ssl.create_default_context()
        if not verify:
            context.check_hostname = False
            context.verify_mode = ssl.CERT_NONE
        if certfile:
            context.load_cert_chain(certfile, keyfile)
        sslobj = context.wrap_socket(cast(socket.socket, self.sock), server_hostname=self.host)
        self.sock = managesieve.SSLFakeSocket(self.sock, sslobj)

        if early is not None:
            return "OK", early
        return self._get_response()


def emit(payload: Payload) -> None:
    line = json.dumps(payload, ensure_ascii=False, sort_keys=True).encode() + b"\n"
    with contextlib.suppress(BrokenPipeError):
        sys.stdout.buffer.write(line)
        sys.stdout.buffer.flush()


def fail(message: str, kind: str, code: str | None = None) -> None:
    payload = {"error": message, "kind": kind}
    if code:
        payload["code"] = code
    line = json.dumps(payload, ensure_ascii=False, sort_keys=True).encode() + b"\n"
    with contextlib.suppress(BrokenPipeError):
        sys.stderr.buffer.write(line)
        sys.stderr.buffer.flush()


def write_script(text: str) -> None:
    with contextlib.suppress(BrokenPipeError):
        sys.stdout.buffer.write(text.encode())
        sys.stdout.buffer.flush()


def read_text(path: str, what: str) -> str:
    try:
        raw = sys.stdin.buffer.read() if path == "-" else Path(path).read_bytes()
    except OSError as exc:
        raise CliError(
            f"cannot read {what} {path}: {exc}",
            kind="config",
            status=USAGE,
        ) from exc
    try:
        return raw.decode()
    except UnicodeDecodeError as exc:
        raise CliError(
            f"{what} {path} is not UTF-8: {exc}",
            kind="config",
            status=USAGE,
        ) from exc


def read_password(path: str | None) -> str:
    if path:
        password = read_text(path, "password file")
        if password.endswith("\r\n"):
            return password[:-2]
        if password.endswith("\n"):
            return password[:-1]
        return password
    password = os.environ.get("SIEVE_PASSWORD")
    if password is not None:
        return password
    raise CliError(
        "set --password-file/SIEVE_PASSWORD_FILE or SIEVE_PASSWORD",
        kind="config",
        status=USAGE,
    )


def validate_name(name: str) -> None:
    if not name or any(char in '"\\' or ord(char) < 0x20 or ord(char) == 0x7F for char in name):
        raise CliError(
            "invalid script name: control characters, '\"' and '\\\\' are not allowed",
            kind="config",
            status=USAGE,
        )


def normalize(text: str) -> str:
    return text.replace("\r\n", "\n").replace("\r", "\n").rstrip("\n")


def rejected(client: Client, action: str) -> CliError:
    return CliError(
        client.response_text or f"{action} failed",
        kind="remote",
        code=client.response_code,
    )


def connect(args: Args, password: str) -> Client:
    assert args.host is not None
    assert args.user is not None
    client = Client(
        args.host,
        args.port,
        use_tls=args.tls,
        tls_verify=args.verify,
        timeout=args.timeout,
    )
    try:
        result = client.login("", args.user, password)
    except Exception:
        with contextlib.suppress(Exception):
            client.logout()
        raise
    if result != "OK":
        with contextlib.suppress(Exception):
            client.logout()
        raise CliError(
            client.response_text or "authentication failed",
            kind="remote",
            code=client.response_code,
        )
    return client


def cmd_list(client: Client, args: Args) -> Payload:
    result, scripts = client.listscripts()
    if result != "OK":
        raise rejected(client, "LISTSCRIPTS")
    return {"scripts": [{"name": name, "active": bool(active)} for name, active in scripts]}


def get_script(client: Client, name: str) -> str:
    result, content = client.getscript(name)
    if result != "OK":
        raise rejected(client, "GETSCRIPT")
    if not isinstance(content, str):
        raise CliError(
            "unexpected GETSCRIPT response",
            kind="protocol",
            status=NETWORK,
        )
    return content


def cmd_get(client: Client, args: Args) -> None:
    validate_name(args.name)
    write_script(get_script(client, args.name))


def cmd_put(client: Client, args: Args) -> Payload:
    validate_name(args.name)
    content = read_text(args.file, "script")
    changed = True
    if args.if_changed:
        result, current = client.getscript(args.name)
        if result == "OK":
            if not isinstance(current, str):
                raise CliError(
                    "unexpected GETSCRIPT response",
                    kind="protocol",
                    status=NETWORK,
                )
            changed = normalize(current) != normalize(content)
        elif result != "NO":
            raise rejected(client, "GETSCRIPT")
    if changed:
        result = client.putscript(args.name, content)
        if result != "OK":
            raise rejected(client, "PUTSCRIPT")
    if args.activate:
        result = client.setactive(args.name)
        if result != "OK":
            raise rejected(client, "SETACTIVE")
    return {
        "name": args.name,
        "changed": changed,
        "activated": args.activate,
        "sha256": hashlib.sha256(content.encode()).hexdigest(),
    }


def cmd_activate(client: Client, args: Args) -> Payload:
    validate_name(args.name)
    result = client.setactive(args.name)
    if result != "OK":
        raise rejected(client, "SETACTIVE")
    return {"active": args.name}


def cmd_deactivate(client: Client, args: Args) -> Payload:
    result = client.setactive("")
    if result != "OK":
        raise rejected(client, "SETACTIVE")
    return {"active": None}


def cmd_delete(client: Client, args: Args) -> Payload:
    validate_name(args.name)
    result = client.deletescript(args.name)
    if result != "OK":
        raise rejected(client, "DELETESCRIPT")
    return {"name": args.name, "deleted": True}


COMMANDS: dict[str, Callable[[Client, Args], Payload | None]] = {
    "list": cmd_list,
    "get": cmd_get,
    "put": cmd_put,
    "activate": cmd_activate,
    "deactivate": cmd_deactivate,
    "delete": cmd_delete,
}


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="sievectl",
        description="Machine-first ManageSieve client.",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""\
examples:
  sievectl --host mail.example.com --user me@example.com \\
      --password-file ~/.config/sievectl/password list
  sievectl ... put rules rules.sieve --activate --if-changed
  sievectl ... get rules > rules.sieve
  sievectl ... deactivate
  sievectl ... delete rules

Connection options go before the command. SIEVE_HOST, SIEVE_PORT,
SIEVE_USER, SIEVE_PASSWORD_FILE, SIEVE_PASSWORD and SIEVE_TIMEOUT
provide defaults. A password file wins over SIEVE_PASSWORD.

  op run --env-file .env -- sievectl ... list
""",
    )
    parser.add_argument("--version", action="version", version=f"sievectl {VERSION}")
    parser.add_argument("--host", default=os.environ.get("SIEVE_HOST"))
    parser.add_argument("--port", type=int, default=os.environ.get("SIEVE_PORT", "4190"))
    parser.add_argument("--user", default=os.environ.get("SIEVE_USER"))
    parser.add_argument(
        "--password-file",
        metavar="PATH",
        default=os.environ.get("SIEVE_PASSWORD_FILE"),
    )
    parser.add_argument(
        "--tls",
        action=argparse.BooleanOptionalAction,
        default=True,
    )
    parser.add_argument(
        "--verify",
        action=argparse.BooleanOptionalAction,
        default=True,
    )
    parser.add_argument(
        "--timeout",
        type=float,
        default=os.environ.get("SIEVE_TIMEOUT", "30"),
    )
    parser.add_argument("-v", "--verbose", action="count", default=0)

    sub = parser.add_subparsers(dest="command", required=True, metavar="COMMAND")
    sub.add_parser("list", help="list scripts")
    get = sub.add_parser("get", help="write a script to stdout")
    get.add_argument("name")
    put = sub.add_parser("put", help="upload a script")
    put.add_argument("name")
    put.add_argument("file", help="path to the script, '-' for stdin")
    put.add_argument("--activate", action="store_true")
    put.add_argument("--if-changed", action="store_true")
    activate = sub.add_parser("activate", help="activate a script")
    activate.add_argument("name")
    sub.add_parser("deactivate", help="disable Sieve processing")
    delete = sub.add_parser("delete", help="delete a script")
    delete.add_argument("name")
    return parser


def main(argv: list[str] | None = None) -> int:
    args = cast(Args, build_parser().parse_args(argv))
    if args.verbose:
        level = logging.INFO if args.verbose == 1 else managesieve.DEBUG0
        logging.basicConfig(
            stream=sys.stderr,
            level=level,
            format="sievectl: {message}",
            style="{",
        )
    try:
        missing = [flag for flag, value in (("--host", args.host), ("--user", args.user)) if not value]
        if missing:
            raise CliError(
                f"missing required option(s): {', '.join(missing)}",
                kind="config",
                status=USAGE,
            )
        if args.password_file == "-" and args.command == "put" and args.file == "-":
            raise CliError(
                "cannot read both the password and the script from stdin",
                kind="config",
                status=USAGE,
            )
        client = connect(args, read_password(args.password_file))
        try:
            payload = COMMANDS[args.command](client, args)
        finally:
            with contextlib.suppress(Exception):
                client.logout()
        if payload is not None:
            emit(payload)
        return OK
    except BrokenPipeError:
        return OK
    except CliError as exc:
        fail(exc.message, exc.kind, exc.code)
        return exc.status
    except ssl.SSLError as exc:
        fail(f"TLS error: {exc}", "network")
        return NETWORK
    except (TimeoutError, OSError) as exc:
        fail(f"network error: {exc}", "network")
        return NETWORK
    except SieveAbort as exc:
        fail(f"protocol error: {exc}", "protocol")
        return NETWORK
    except SieveError as exc:
        fail(f"client error: {exc}", "client")
        return USAGE
    except KeyboardInterrupt:
        return 130


if __name__ == "__main__":
    sys.exit(main())
