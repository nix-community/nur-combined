#!/usr/bin/env python3
import json
import os
import re
import subprocess
import urllib.parse
import urllib.request
from pathlib import Path


OWNER = "escarneiro"
REPO = "gt4-staticrecomp"
BRANCH = "task/074-linux-host-build"
BASE_VERSION = "1.3.0"
PACKAGE = Path(os.environ["GT4RECOMP_HOST_PACKAGE"])
API = f"https://api.github.com/repos/{OWNER}/{REPO}/branches/{urllib.parse.quote(BRANCH, safe='')}"


def source_hash(rev):
    url = f"https://github.com/{OWNER}/{REPO}/archive/{rev}.tar.gz"
    base32 = subprocess.run(
        ["nix-prefetch-url", "--unpack", url],
        check=True,
        capture_output=True,
        text=True,
    ).stdout.splitlines()[-1]
    return subprocess.run(
        ["nix", "hash", "convert", "--to", "sri", "--hash-algo", "sha256", base32],
        check=True,
        capture_output=True,
        text=True,
    ).stdout.strip()


def main():
    request = urllib.request.Request(
        API,
        headers={
            "Accept": "application/vnd.github+json",
            "User-Agent": "nurpkgs-gt4recomp-host-updater",
        },
    )
    with urllib.request.urlopen(request) as response:
        branch = json.load(response)
    rev = branch["commit"]["sha"]
    date = branch["commit"]["commit"]["author"]["date"][:10]
    version = f"{BASE_VERSION}-unstable-{date}"
    digest = source_hash(rev)

    text = PACKAGE.read_text()
    replacements = {
        "version": f'version = "{version}";',
        "rev": f'rev = "{rev}";',
        "hash": f'hash = "{digest}";',
    }
    patterns = {
        "version": r'version = "[^"]+";',
        "rev": r'rev = "[^"]+";',
        "hash": r'hash = "[^"]+";',
    }
    for key, replacement in replacements.items():
        text, count = re.subn(patterns[key], lambda _: replacement, text, count=1)
        if count != 1:
            raise SystemExit(f"package.nix: expected one {key} field")
    PACKAGE.write_text(text)


if __name__ == "__main__":
    main()
