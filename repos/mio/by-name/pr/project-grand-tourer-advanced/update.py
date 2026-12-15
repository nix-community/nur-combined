#!/usr/bin/env python3
"""Bump project-grand-tourer-advanced to the latest upstream release tag."""

from __future__ import annotations

import json
import re
import subprocess
import sys
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

OWNER = "PrimeTimerer"
REPO = "Project-Grand-Tourer-Advanced"
PACKAGE = Path("by-name/pr/project-grand-tourer-advanced/package.nix")
SRC_URL = f"https://github.com/{OWNER}/{REPO}.git"


def run(argv: list[str]) -> str:
    result = subprocess.run(argv, capture_output=True, text=True)
    if result.returncode != 0:
        raise SystemExit(f"{' '.join(argv)} failed:\n{result.stderr or result.stdout}")
    return result.stdout


def api(path: str):
    request = urllib.request.Request(
        f"https://api.github.com/repos/{path}",
        headers={"User-Agent": "project-grand-tourer-advanced-nix-updater"},
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)


def replace_once(text: str, pattern: str, replacement: str) -> str:
    updated, count = re.subn(pattern, replacement, text, count=1)
    if count != 1:
        raise SystemExit(f"update.py: could not match {pattern!r} in {PACKAGE}")
    return updated


def latest_release_tag() -> tuple[str, str]:
    release = api(f"{OWNER}/{REPO}/releases/latest")
    tag = release["tag_name"]
    published = release.get("published_at") or release.get("created_at")
    if not published:
        raise SystemExit("release has no published_at/created_at")
    day = (
        datetime.fromisoformat(published.replace("Z", "+00:00"))
        .astimezone(timezone.utc)
        .date()
        .isoformat()
    )
    return tag, day


def prefetch_git_sri(tag: str) -> str:
    result = run(
        [
            "nix-prefetch-git",
            "--quiet",
            "--url",
            SRC_URL,
            "--rev",
            f"refs/tags/{tag}",
            "--fetch-submodules",
        ]
    )
    return json.loads(result)["hash"]


def main() -> None:
    root = Path(run(["git", "rev-parse", "--show-toplevel"]).strip())
    package = root / PACKAGE
    if len(sys.argv) > 1:
        tag = sys.argv[1]
        release = api(f"{OWNER}/{REPO}/releases/tags/{tag}")
        published = release.get("published_at") or release.get("created_at")
        day = (
            datetime.fromisoformat(published.replace("Z", "+00:00"))
            .astimezone(timezone.utc)
            .date()
            .isoformat()
        )
    else:
        tag, day = latest_release_tag()

    version = f"0.1.0-unstable-{day}"
    source_hash = prefetch_git_sri(tag)

    text = package.read_text(encoding="utf-8")
    text = replace_once(text, r'(?m)^  version = "[^"]+";$', f'  version = "{version}";')
    text = replace_once(
        text,
        r'(?ms)(  src = fetchgit \{\n    url = "[^"]+";\n    tag = ")[^"]+(";\n'
        r'    fetchSubmodules = true;\n    hash = ")[^"]+(";)',
        rf"\g<1>{tag}\g<2>{source_hash}\g<3>",
    )
    package.write_text(text, encoding="utf-8")
    print(f"Updated {REPO} to {tag} ({version}), hash {source_hash}")


if __name__ == "__main__":
    main()
