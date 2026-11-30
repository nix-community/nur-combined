#!/usr/bin/env python3
"""Update itsytv and the itsytv-core revision it is built against.

`nix-update` moves the app tag, version and source hash. Itsytv's UI is a thin
layer over github.com/nickustinov/itsytv-core, which upstream checks out as a
sibling directory; the core repository has no release tags after 1.0.0, so the
matching revision is the newest core commit at the time the app tag was cut.
Keep that pin (and the resolved SwiftPM cache) in step with the app version.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import urllib.parse
import urllib.request
from pathlib import Path

ATTR = "itsytv"
PKG_REL = Path("by-name/it/itsytv/package.nix")
CORE_REPO = "nickustinov/itsytv-core"
CORE_TARBALL_URL = "https://github.com/{repo}/archive/{rev}.tar.gz"
COMMITS_URL = "https://api.github.com/repos/{repo}/commits"
VERSION_RE = re.compile(r'(?m)^\s*version = "([^"]+)";')
CORE_REV_RE = re.compile(r'(?m)^(\s*coreRev\s*=\s*)"[^"]+";')


def run(cmd: list[str], cwd: Path, *, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, cwd=cwd, text=True, capture_output=True, check=check)


def repo_root() -> Path:
    result = run(["git", "rev-parse", "--show-toplevel"], Path.cwd(), check=False)
    if result.returncode != 0:
        raise SystemExit(f"error: not in a git checkout:\n{result.stderr}")
    return Path(result.stdout.strip())


def http_json(url: str) -> object:
    request = urllib.request.Request(
        url,
        headers={
            "Accept": "application/vnd.github+json",
            "User-Agent": "nixpkgs-itsytv-updater",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return json.loads(response.read().decode("utf-8"))
    except Exception as error:
        raise SystemExit(f"error: could not fetch {url}: {error}") from error


def app_tag_date(version: str) -> str:
    tag = urllib.parse.quote(f"v{version}", safe="")
    commit = http_json(f"https://api.github.com/repos/nickustinov/itsytv-macos/commits/{tag}")
    return commit["commit"]["committer"]["date"]


def core_revision_at(date: str) -> str:
    url = f"{COMMITS_URL.format(repo=CORE_REPO)}?until={urllib.parse.quote(date, safe='')}&per_page=1"
    commits = http_json(url)
    if not commits:
        raise SystemExit(f"error: no {CORE_REPO} commit found at or before {date}")
    return commits[0]["sha"]


def sri_hash(url: str, root: Path) -> str:
    prefetch = run(["nix-prefetch-url", "--unpack", url], root)
    raw = prefetch.stdout.strip().splitlines()[-1]
    convert = run(
        ["nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", raw],
        root,
    )
    return convert.stdout.strip()


def set_core(text: str, rev: str, hash_value: str) -> str:
    text, count = CORE_REV_RE.subn(
        lambda match: f'{match.group(1)}"{rev}";',
        text,
        count=1,
    )
    if count != 1:
        raise SystemExit("error: could not update coreRev in package.nix")

    start = re.search(r"(?m)^([ \t]*)coreSrc = fetchFromGitHub \{", text)
    if start is None:
        raise SystemExit("error: could not find the coreSrc fetchFromGitHub block")
    indent = start.group(1)
    end_marker = f"\n{indent}}};"
    end = text.find(end_marker, start.end())
    if end < 0:
        raise SystemExit("error: unterminated coreSrc fetchFromGitHub block")
    end += len(end_marker)

    block = text[start.start() : end]
    block, count = re.subn(
        r'(?m)^(\s*hash = )"[^"]+";',
        lambda match: f'{match.group(1)}"{hash_value}";',
        block,
        count=1,
    )
    if count != 1:
        raise SystemExit("error: could not update the coreSrc hash")
    return text[: start.start()] + block + text[end:]


def main() -> int:
    root = repo_root()
    package = root / PKG_REL
    original = package.read_text(encoding="utf-8")
    attr = os.environ.get("UPDATE_NIX_ATTR_PATH", ATTR)

    status = subprocess.run(
        ["nix-update", attr, *sys.argv[1:]],
        cwd=root,
        check=False,
    ).returncode
    if status != 0:
        return status

    try:
        text = package.read_text(encoding="utf-8")
        match = VERSION_RE.search(text)
        if match is None:
            raise SystemExit("error: could not find the itsytv version")
        version = match.group(1)

        rev = core_revision_at(app_tag_date(version))
        current = CORE_REV_RE.search(text)
        if current is None:
            raise SystemExit("error: could not find coreRev in package.nix")

        if f'"{rev}"' not in current.group(0):
            fetched = sri_hash(CORE_TARBALL_URL.format(repo=CORE_REPO, rev=rev), root)
            text = set_core(text, rev, fetched)
            package.write_text(text, encoding="utf-8")

        # The SwiftPM cache depends on the core revision and on the app's
        # project.yml, so refresh its hash even when the core pin stands still.
        status = subprocess.run(
            ["nix-update", attr, "--subpackage", "spmDeps"],
            cwd=root,
            check=False,
        ).returncode
        if status != 0:
            raise SystemExit(status)

        print(f"itsytv {version}: itsytv-core {rev}")
    except BaseException:
        package.write_text(original, encoding="utf-8")
        raise

    return 0


if __name__ == "__main__":
    sys.exit(main())
