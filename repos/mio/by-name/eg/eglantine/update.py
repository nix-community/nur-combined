#!/usr/bin/env python3
"""Update Eglantine from the newest release tag and refresh its CPM manifest."""

from __future__ import annotations

import json
import re
import subprocess
import urllib.request
from pathlib import Path


REPO = "Eglantine-Community/Eglantine"
REPO_URL = f"https://github.com/{REPO}.git"
PACKAGE = Path("by-name/eg/eglantine/package.nix")
CPMFILE = Path("by-name/eg/eglantine/cpmfile.json")
TAG_RE = re.compile(r"v(\d+\.\d+\.\d+)")


def run(*args: str) -> str:
    return subprocess.check_output(args, text=True).strip()


def tags() -> list[tuple[tuple[int, ...], str]]:
    """Every stable release tag (v<major>.<minor>.<patch>), without rc/daily tags."""
    found = []
    for line in run("git", "ls-remote", "--tags", "--refs", REPO_URL).splitlines():
        ref = line.split("\t", 1)[1].removeprefix("refs/tags/")
        match = TAG_RE.fullmatch(ref)
        if match:
            found.append((tuple(map(int, match.group(1).split("."))), ref))
    if not found:
        raise SystemExit("error: no stable Eglantine release tag found")
    return found


def revision_for(tag: str) -> str:
    output = run("git", "ls-remote", "--tags", REPO_URL)
    fallback = None
    for line in output.splitlines():
        if f"refs/tags/{tag}^{{}}" in line:
            return line[:40]
        if f"refs/tags/{tag}" in line:
            fallback = line[:40]
    if fallback is not None:
        return fallback
    raise SystemExit(f"error: could not resolve Eglantine tag {tag}")


def sri_hash(url: str) -> str:
    base32 = run("nix-prefetch-url", "--unpack", url).splitlines()[-1]
    return run("nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", base32)


def replace_once(text: str, pattern: str, replacement: str, label: str) -> str:
    updated, count = re.subn(pattern, replacement, text, count=1, flags=re.MULTILINE)
    if count != 1:
        raise SystemExit(f"error: could not update {label}")
    return updated


def main() -> None:
    root = Path(run("git", "rev-parse", "--show-toplevel"))
    package_path = root / PACKAGE
    cpmfile_path = root / CPMFILE

    tag = max(tags())[1]
    version = tag.removeprefix("v")
    revision = revision_for(tag)

    text = package_path.read_text()
    old = re.search(r'(?m)^  version = "([^"]+)";', text)
    if old is None:
        raise SystemExit("error: could not determine the Eglantine version")
    old_version = old.group(1)
    source_hash = sri_hash(f"https://github.com/{REPO}/archive/refs/tags/{tag}.tar.gz")

    text = replace_once(text, r'(?m)^  version = "[^"]+";', f'  version = "{version}";', "version")
    text = replace_once(text, r'(?m)^    hash = "[^"]+";', f'    hash = "{source_hash}";', "source hash")
    package_path.write_text(text)

    with urllib.request.urlopen(
        f"https://raw.githubusercontent.com/{REPO}/{revision}/cpmfile.json", timeout=60
    ) as response:
        manifest_text = response.read().decode()
    json.loads(manifest_text)
    cpmfile_path.write_text(manifest_text)

    print(f"eglantine: {old_version} -> {version} ({tag}, {revision})")


if __name__ == "__main__":
    main()
