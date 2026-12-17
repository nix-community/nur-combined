#!/usr/bin/env python3
"""Import only requested Huawei archives. Signed URLs never leave the process."""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import pty
import re
import select
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

URL_RE = re.compile(rb"https://[^\s\x00'\"<>]+")
AGREEMENT = b"Sign the agreement?"
PROMPT = (b"password", b"Password", b"verification code", "验证码".encode())
LOGIN = "run `hdx auth login` on this machine"
NAME_RE = re.compile(r"[A-Za-z0-9._+-]+")
HASH_RE = re.compile(r"sha256-[A-Za-z0-9+/]{43}=")


def filename_of(url: str) -> str:
    path = urllib.parse.unquote(urllib.parse.urlparse(url).path)
    return path.rsplit("/", 1)[-1]


def find_hdx() -> str:
    candidates: list[Path] = []
    override = os.environ.get("HDX", "").strip()
    if override:
        candidates.append(Path(override))
    found = shutil.which("hdx")
    if found:
        candidates.append(Path(found))
    home = Path.home()
    candidates.extend(
        [
            home / ".local/bin/hdx",
            home / ".cargo/bin/hdx",
            home / ".nix-profile/bin/hdx",
        ]
    )
    fallback = os.environ.get("HDX_FALLBACK", "").strip()
    if fallback:
        candidates.append(Path(fallback))
    seen: set[Path] = set()
    for candidate in candidates:
        resolved = candidate.expanduser()
        if resolved in seen:
            continue
        seen.add(resolved)
        if not (resolved.is_file() and os.access(resolved, os.X_OK)):
            continue
        if resolved.name.lower().endswith(".exe"):
            raise SystemExit(
                "Refusing to run a Windows hdx.exe. Put a Linux hdx binary on PATH, "
                "then rerun `nix run .#fetch-deveco`."
            )
        return str(resolved)
    raise SystemExit(
        "hdx is not available. The DevEco fetch runs the hdx package from "
        "this repository; rerun `nix run .#fetch-deveco`."
    )


def credentials_path() -> Path:
    config = os.environ.get("XDG_CONFIG_HOME", "").strip()
    if config:
        return Path(config) / "hdx" / "credentials.json"
    return Path.home() / ".config" / "hdx" / "credentials.json"


def require_credentials() -> None:
    path = credentials_path()
    if not path.is_file() or path.stat().st_size == 0:
        raise SystemExit(LOGIN)


def run_hdx(hdx: str, args: list[str], timeout: int) -> tuple[int, bytes]:
    master, slave = pty.openpty()
    proc = subprocess.Popen(
        [hdx, *args],
        stdin=slave,
        stdout=slave,
        stderr=slave,
        close_fds=True,
    )
    os.close(slave)
    captured = bytearray()
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        remaining = deadline - time.monotonic()
        ready, _, _ = select.select([master], [], [], min(5, remaining))
        if ready:
            try:
                chunk = os.read(master, 65536)
            except OSError:
                chunk = b""
            if not chunk:
                break
            captured += chunk
            if any(prompt in captured for prompt in PROMPT):
                proc.kill()
                proc.wait()
                os.close(master)
                raise SystemExit(LOGIN)
            if AGREEMENT in captured:
                proc.kill()
                proc.wait()
                os.close(master)
                raise SystemExit("Review Huawei's agreement interactively before using fetch-deveco.")
        if proc.poll() is not None and not ready:
            break
    else:
        proc.kill()
        proc.wait()
        os.close(master)
        raise SystemExit(f"hdx {' '.join(args)} timed out after {timeout}s")
    code = proc.wait()
    os.close(master)
    return code, bytes(captured)


def urls_from(captured: bytes) -> list[str]:
    found: list[str] = []
    for match in URL_RE.findall(captured):
        url = match.decode("ascii", "ignore").rstrip(").,]}>\"'")
        if url not in found:
            found.append(url)
    return found


def download(url: str, dest: Path) -> None:
    temporary = dest.with_suffix(dest.suffix + ".partial")
    request = urllib.request.Request(
        url,
        headers={"User-Agent": "nur-packages-deveco"},
    )
    read = 0
    next_report = 256 * 1024 * 1024
    try:
        with urllib.request.urlopen(request, timeout=120) as response, temporary.open("wb") as output:
            while True:
                block = response.read(1024 * 1024)
                if not block:
                    break
                output.write(block)
                read += len(block)
                if read >= next_report:
                    print(f"downloaded {read // (1024 * 1024)} MiB", file=sys.stderr)
                    next_report += 256 * 1024 * 1024
    except (urllib.error.URLError, TimeoutError, OSError):
        temporary.unlink(missing_ok=True)
        raise SystemExit("download failed") from None
    if read == 0:
        temporary.unlink(missing_ok=True)
        raise SystemExit("download failed")
    os.replace(temporary, dest)
    print(f"saved {dest.name} ({read // (1024 * 1024)} MiB)", file=sys.stderr)


def add_flat(path: Path) -> None:
    result = subprocess.run(
        [
            "nix",
            "store",
            "add",
            "--mode",
            "flat",
            "--hash-algo",
            "sha256",
            "--name",
            path.name,
            str(path),
        ],
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    if result.returncode != 0 or not result.stdout.strip().endswith("-" + path.name):
        raise SystemExit(f"could not add {path.name} to the Nix store")


TOOLS = {"cli": "command-line-tools-for-hmos", "mac": "deveco-studio"}
PINS = {"cli": "deveco-command-line-tools", "mac": "deveco-studio"}


def fetch_tool(hdx: str, component: str, directory: Path, pin: dict) -> Path:
    tool = TOOLS[component]
    code, captured = run_hdx(hdx, ["-v", "dget", tool], timeout=180)
    chosen = next((url for url in urls_from(captured) if filename_of(url) == pin["name"]), None)
    if not chosen or code != 0:
        raise SystemExit(f"hdx did not return the pinned {tool} archive")
    dest = directory / pin["name"]
    download(chosen, dest)
    if flat_sri(dest) != pin["hash"]:
        raise SystemExit(f"{component}: Huawei archive failed SHA-256 verification")
    return dest


def flat_sri(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    sri = "sha256-" + base64.b64encode(digest.digest()).decode()
    if not HASH_RE.fullmatch(sri):
        raise SystemExit("archive hash is not safe to record")
    return sri


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--component", choices=["both", *TOOLS], default="both")
    parser.add_argument("--output-dir", type=Path)
    args = parser.parse_args()
    pins = json.loads(Path(os.environ.get(
        "DEVECO_PINS", Path(__file__).with_name("versions.json")
    )).read_text())
    components = list(TOOLS) if args.component == "both" else [args.component]
    require_credentials()
    hdx = find_hdx()
    code, _captured = run_hdx(hdx, ["auth", "refresh"], timeout=180)
    if code != 0:
        raise SystemExit(LOGIN)

    with tempfile.TemporaryDirectory(prefix="deveco-fetch-") as raw:
        directory = Path(raw)
        for component in components:
            pin = pins[PINS[component]]
            if not NAME_RE.fullmatch(pin["name"]) or not HASH_RE.fullmatch(pin["hash"]):
                raise SystemExit("unsafe archive metadata")
            path = fetch_tool(hdx, component, directory, pin)
            if args.output_dir:
                args.output_dir.mkdir(parents=True, exist_ok=True)
                shutil.move(path, args.output_dir / f"{component}.zip")
            else:
                add_flat(path)


if __name__ == "__main__":
    main()
