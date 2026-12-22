#!/usr/bin/env python3
"""Bump project-tourline-5 (and windows ZIP) to the latest GitHub release.

Also refreshes the coupled ps3recomp pin from Tourline's config/ps3recomp.json
so package.nix stays aligned with scripts/setup_runtime.py. The local
ps3recomp-linux.patch may need a manual rebase after a runtime pin move.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import urllib.parse
import urllib.request
from pathlib import Path

OWNER = "mathewdouglas"
REPO = "Project-Tourline-5"
PS3_OWNER = "sp00nznet"
PS3_REPO = "ps3recomp"


def run(*args: str) -> str:
    return subprocess.check_output(args, text=True).strip()


def root() -> Path:
    return Path(run("git", "rev-parse", "--show-toplevel"))


def latest_release() -> tuple[str, str]:
    upstream = f"https://github.com/{OWNER}/{REPO}"
    request = urllib.request.Request(f"{upstream}/releases/latest", method="HEAD")
    with urllib.request.urlopen(request, timeout=60) as response:
        path = urllib.parse.urlsplit(response.url).path
    tag = urllib.parse.unquote(path.rsplit("/", 1)[-1])
    if not re.fullmatch(r"v[0-9]+(?:\.[0-9]+)+", tag):
        raise SystemExit(f"No stable release for {OWNER}/{REPO}: {path}")
    ref = f"refs/tags/{tag}"
    remote = run("git", "ls-remote", f"{upstream}.git", ref, f"{ref}^{{}}")
    refs = {name: sha for sha, name in (line.split("\t") for line in remote.splitlines())}
    rev = refs.get(f"{ref}^{{}}", refs.get(ref))
    if rev is None:
        raise SystemExit(f"Could not resolve {tag}")
    return tag.removeprefix("v"), rev


def prefetch_github(owner: str, repo: str, rev: str) -> str:
    digest = run("nix-prefetch-url", "--unpack", f"https://github.com/{owner}/{repo}/archive/{rev}.tar.gz")
    return run("nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", digest)


def replace1(text: str, pattern: str, replacement: str) -> str:
    updated, n = re.subn(pattern, replacement, text, count=1, flags=re.M)
    if n != 1:
        raise SystemExit(f"update.py: could not match {pattern!r}")
    return updated


def main() -> None:
    package = (
        Path(os.environ["PACKAGE_OVERRIDE"])
        if "PACKAGE_OVERRIDE" in os.environ
        else root() / "by-name/pr/project-tourline-5/package.nix"
    )
    windows_update = root() / "by-name/pr/project-tourline-5-windows/update.sh"

    version, rev = latest_release()
    text = package.read_text()
    cur = re.search(r'^  version = "([^"]+)";', text, re.M)
    if not cur:
        raise SystemExit("no version in package.nix")

    changed = False
    if cur.group(1) != version:
        src_hash = prefetch_github(OWNER, REPO, rev)
        text = replace1(text, r'^  version = "[^"]+";', f'  version = "{version}";')
        text = replace1(
            text,
            r'(repo = "Project-Tourline-5";\n    rev = ")[^"]+"; # tag [^\n]+',
            rf'\g<1>{rev}"; # tag v{version}',
        )
        text = replace1(
            text,
            r'(repo = "Project-Tourline-5";\n    rev = "[^"]+"; # tag[^\n]*\n    hash = ")[^"]+(")',
            rf"\g<1>{src_hash}\2",
        )
        changed = True
        print(f"Updated project-tourline-5 to {version} ({rev}, {src_hash})")
    else:
        print(f"project-tourline-5 is already at {version}")

    # Coupled ps3recomp pin from Tourline's runtime manifest at this release.
    req = urllib.request.Request(
        f"https://raw.githubusercontent.com/{OWNER}/{REPO}/{rev}/config/ps3recomp.json",
        headers={"User-Agent": "nurpkgs-update"},
    )
    with urllib.request.urlopen(req) as resp:
        manifest = json.load(resp)
    ps3_rev = manifest["commit"]
    cur_ps3 = re.search(
        r'repo = "ps3recomp";\n    rev = "([^"]+)";',
        text,
    )
    if not cur_ps3:
        raise SystemExit("no ps3recomp rev in package.nix")
    if cur_ps3.group(1) != ps3_rev:
        ps3_hash = prefetch_github(PS3_OWNER, PS3_REPO, ps3_rev)
        text = replace1(
            text,
            r'(repo = "ps3recomp";\n    rev = ")[^"]+(")',
            rf"\g<1>{ps3_rev}\2",
        )
        text = replace1(
            text,
            r'(repo = "ps3recomp";\n    rev = "[^"]+";\n    hash = ")[^"]+(")',
            rf"\g<1>{ps3_hash}\2",
        )
        changed = True
        print(f"Updated ps3recomp pin to {ps3_rev} ({ps3_hash})")
        print(
            f"Note: rebase by-name/pr/project-tourline-5/ps3recomp-linux.patch "
            f"against {ps3_rev} if it no longer applies "
            f"(Tourline patch: {manifest.get('patch', '?')})."
        )
    else:
        print(f"ps3recomp pin already at {ps3_rev}")

    if changed:
        package.write_text(text)
        run("nixfmt", str(package))

    subprocess.check_call(["bash", str(windows_update), f"v{version}"])


if __name__ == "__main__":
    main()
