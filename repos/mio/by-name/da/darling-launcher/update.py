#!/usr/bin/env python3
"""Update darling-launcher.

Upstream has no releases or tags, so nix-update tracks the default branch and
writes "0-unstable-<date>". The project's CMake version is 0.1, so keep the
release base and date the snapshot instead: "<base>-unstable-<date>".
"""
import re
import subprocess
import sys
from pathlib import Path

VERSION = re.compile(r'(?m)^(\s*version = )"([^"]*)"')
BASE = re.compile(r"^(\d+(?:\.\d+)*)")
DATE = re.compile(r"(\d{4}-\d{2}-\d{2})")


def repo_root() -> Path:
    try:
        return Path(
            subprocess.check_output(
                ["git", "rev-parse", "--show-toplevel"],
                text=True,
                stderr=subprocess.DEVNULL,
            ).strip()
        )
    except Exception:
        return Path.cwd()


def main() -> int:
    package = repo_root() / "by-name/da/darling-launcher/package.nix"
    current = VERSION.search(package.read_text(encoding="utf-8"))
    base = BASE.match(current.group(2)) if current else None

    status = subprocess.run(
        ["nix-update", "--version=branch", "darling-launcher", *sys.argv[1:]],
        cwd=repo_root(),
        check=False,
    ).returncode

    # Normalise even when nix-update exits non-zero: it may have already
    # written the raw "0-unstable-..." version before failing.
    if base:
        content = package.read_text(encoding="utf-8")
        updated = VERSION.search(content)
        date = DATE.search(updated.group(2)) if updated else None
        if date:
            version = f"{base.group(1)}-unstable-{date.group(1)}"
            if updated.group(2) != version:
                content = VERSION.sub(
                    lambda match: f'{match.group(1)}"{version}"', content, count=1
                )
                package.write_text(content, encoding="utf-8")
                print(f"Normalised version to {version}")

    return status


if __name__ == "__main__":
    sys.exit(main())
