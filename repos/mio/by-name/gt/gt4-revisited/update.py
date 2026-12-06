#!/usr/bin/env python3
"""Update GT4 Revisited to its latest tagged release."""

from __future__ import annotations

import json
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

REPOSITORY = "matt-pulsipher/GT4-revisited"
PACKAGE = Path("by-name/gt/gt4-revisited/package.nix")


def run(argv: list[str]) -> str:
    result = subprocess.run(argv, capture_output=True, text=True)
    if result.returncode != 0:
        raise SystemExit(f"{' '.join(argv)} failed:\n{result.stderr or result.stdout}")
    return result.stdout


def api(path: str) -> dict:
    request = urllib.request.Request(
        f"https://api.github.com/repos/{path}",
        headers={"User-Agent": "gt4-revisited-nix-updater"},
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)


def prefetch_git_sri(url: str, rev: str) -> str:
    result = run(
        ["nix-prefetch-git", "--quiet", "--url", url, "--rev", rev, "--fetch-submodules"]
    )
    return json.loads(result)["hash"]


def replace_once(text: str, pattern: str, replacement: str) -> str:
    updated, count = re.subn(pattern, replacement, text, count=1)
    if count != 1:
        raise SystemExit(f"update.py: could not match {pattern!r} in {PACKAGE}")
    return updated


def latest_tag() -> str:
    tags = [tag["name"] for tag in api(f"{REPOSITORY}/tags")]
    releases = [tag for tag in tags if re.fullmatch(r"v\d+\.\d+\.\d+", tag)]
    if not releases:
        raise SystemExit(f"no vX.Y.Z release tag found for {REPOSITORY}")
    return max(releases, key=lambda tag: tuple(map(int, tag[1:].split("."))))


def main() -> None:
    root = Path(run(["git", "rev-parse", "--show-toplevel"]).strip())
    package = root / PACKAGE
    target = sys.argv[1] if len(sys.argv) > 1 else latest_tag()
    if not re.fullmatch(r"v\d+\.\d+\.\d+", target):
        raise SystemExit(f"not a vX.Y.Z release tag: {target}")
    version = target.removeprefix("v")

    source_hash = prefetch_git_sri(f"https://github.com/{REPOSITORY}.git", target)

    text = package.read_text(encoding="utf-8")
    text = replace_once(text, r'(?m)^  version = "[^"]+";$', f'  version = "{version}";')
    text = replace_once(
        text,
        r'(?ms)(  src = fetchFromGitHub \{\n    owner = "matt-pulsipher";\n'
        r'    repo = "GT4-revisited";\n    tag = "v\$\{version\}";\n    hash = ")[^"]+(";)',
        rf"\g<1>{source_hash}\g<2>",
    )
    package.write_text(text, encoding="utf-8")
    run(["nixfmt", str(package)])

    print(f"updated {REPOSITORY} to {target}")


if __name__ == "__main__":
    main()
