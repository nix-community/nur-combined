#!/usr/bin/env python3
"""Update OnlySwitch and its SwiftPM cache hash.

`nix-update` moves the release tag, source hash, and SwiftPM cache hash.
Skip invoking `nix-update` when already at the latest stable release tag so
idempotent runs do not re-resolve SwiftPM packages.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

ATTR = "onlyswitch"
PKG_REL = Path("by-name/on/onlyswitch/package.nix")
VERSION_RE = re.compile(r'(?m)^\s*version = "([^"]+)";')


def run(cmd: list[str], cwd: Path, *, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, cwd=cwd, text=True, capture_output=True, check=check)


def repo_root() -> Path:
    result = run(["git", "rev-parse", "--show-toplevel"], Path.cwd(), check=False)
    if result.returncode != 0:
        raise SystemExit(f"error: not in a git checkout:\n{result.stderr}")
    return Path(result.stdout.strip())


def http_text(url: str) -> str:
    headers = {
        "Accept": "application/vnd.github+json",
        "User-Agent": "nixpkgs-onlyswitch-updater",
    }
    token = os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    request = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return response.read().decode("utf-8")
    except Exception as error:
        raise SystemExit(f"error: could not fetch {url}: {error}") from error


def main() -> int:
    root = repo_root()
    package = root / PKG_REL
    original = package.read_text(encoding="utf-8")
    current_match = VERSION_RE.search(original)
    if current_match is None:
        raise SystemExit("error: could not find the onlyswitch version")
    releases = json.loads(
        http_text("https://api.github.com/repos/jacklandrin/OnlySwitch/releases?per_page=100&page=1")
    )
    stable_versions = [
        match.group(1)
        for release in releases
        if (match := re.fullmatch(r"release_(.+)", release.get("tag_name", "")))
    ]
    if not stable_versions:
        raise SystemExit("error: no stable release tag found for OnlySwitch")
    latest = max(stable_versions, key=lambda value: tuple(map(int, re.findall(r"\d+", value))))
    if latest == current_match.group(1):
        print(f"onlyswitch is already at the latest stable release ({latest}); skipping SwiftPM resolution")
        return 0

    return subprocess.run(
        [
            "nix-update",
            "--use-github-releases",
            "--version-regex",
            r"release_(.*)",
            "--subpackage",
            "spmDeps",
            os.environ.get("UPDATE_NIX_ATTR_PATH", ATTR),
            *sys.argv[1:],
        ],
        cwd=root,
        check=False,
    ).returncode


if __name__ == "__main__":
    sys.exit(main())
