#!/usr/bin/env python3
"""Update flectar-mail from upstream main and keep its Cargo version base."""

import re
import subprocess
import sys
from pathlib import Path


def main():
    root = Path(
        subprocess.check_output(
            ["git", "rev-parse", "--show-toplevel"], text=True
        ).strip()
    )
    package = root / "by-name/fl/flectar-mail/package.nix"

    subprocess.run(
        [
            "nix-update",
            "--flake",
            "--version=branch=main",
            "flectar-mail",
            *sys.argv[1:],
        ],
        cwd=root,
        check=True,
    )

    content = package.read_text(encoding="utf-8")
    version_match = re.search(r'(?m)^  version = "([^\"]+)";', content)
    if not version_match:
        raise SystemExit("nix-update did not produce a package version")
    # nix-update reads Cargo.toml for the base version and appends the branch
    # date. Only reject a broken result; do not keep the previous base version.
    if not re.search(r"\d{4}-\d{2}-\d{2}$", version_match.group(1)):
        raise SystemExit(
            f"unexpected package version from nix-update: {version_match.group(1)}"
        )


if __name__ == "__main__":
    main()
