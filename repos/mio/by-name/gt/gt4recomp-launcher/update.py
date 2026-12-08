#!/usr/bin/env python3
import io
import json
import os
import re
import subprocess
import tarfile
import tempfile
import urllib.parse
import urllib.request
from pathlib import Path


OWNER = "escarneiro"
REPO = "gt4-staticrecomp"
BRANCH = "main"
BASE_VERSION = "1.3.1"
PACKAGE = Path(os.environ["GT4RECOMP_LAUNCHER_PACKAGE"])
API = f"https://api.github.com/repos/{OWNER}/{REPO}/branches/{urllib.parse.quote(BRANCH, safe='')}"


def source_hash(owner, repo, rev):
    # The NAR hash of the unpacked archive is the hash fetchFromGitHub checks.
    # Hashing the tree ourselves avoids nix-prefetch-url, whose Nix 2.36 binary
    # aborts with a Scudo error when the update script captures its output.
    url = f"https://codeload.github.com/{owner}/{repo}/tar.gz/{rev}"
    request = urllib.request.Request(url, headers={"User-Agent": "nurpkgs-gt4recomp-updater"})
    with urllib.request.urlopen(request, timeout=300) as response:
        archive = response.read()
    with tempfile.TemporaryDirectory() as tmp:
        with tarfile.open(fileobj=io.BytesIO(archive), mode="r:gz") as tar:
            tar.extractall(tmp, filter="data")
        entries = os.listdir(tmp)
        if len(entries) != 1:
            raise SystemExit(f"expected one top-level directory in {url}")
        return subprocess.run(
            ["nix", "hash", "path", "--sri", os.path.join(tmp, entries[0])],
            check=True,
            capture_output=True,
            text=True,
        ).stdout.strip()


def read_url(url):
    request = urllib.request.Request(
        url, headers={"User-Agent": "nurpkgs-gt4recomp-launcher-updater"}
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


def main():
    branch = json.loads(read_url(API))
    rev = branch["commit"]["sha"]
    date = branch["commit"]["commit"]["author"]["date"][:10]
    version = f"{BASE_VERSION}-unstable-{date}"
    raw = f"https://raw.githubusercontent.com/{OWNER}/{REPO}/{rev}"
    producer = read_url(f"{raw}/scripts/ee_producer.py").decode()
    donor_rev = re.search(r"^DONOR_COMMIT = '([0-9a-f]{40})'$", producer, re.MULTILINE).group(1)
    lock = read_url(f"{raw}/tools/wgsl_spirv/Cargo.lock")
    digest = source_hash(OWNER, REPO, rev)
    donor_digest = source_hash("snuri00", "ps2-web-recomp", donor_rev)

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
    text, count = re.subn(
        r'donorPin = \{\s*rev = "[^"]+";\s*hash = "[^"]+";',
        f'donorPin = {{\n        rev = "{donor_rev}";\n        hash = "{donor_digest}";',
        text,
    )
    if count != 1:
        raise SystemExit("package.nix: expected one donor pin")
    PACKAGE.with_name("wgsl-spirv-Cargo.lock").write_bytes(lock)
    PACKAGE.write_text(text)


if __name__ == "__main__":
    main()
