#!/usr/bin/env python3
import json
import os
import re
import subprocess
import urllib.request
from pathlib import Path

PACKAGE_OVERRIDE = os.environ.get("GT5_RECOMP_PACKAGE")
TAG_OVERRIDE = os.environ.get("GT5_RECOMP_TAG")
OWNER = "MormonFTP-hub"
REPO = "gt5-recomp"
PS3_OWNER = "sp00nznet"
PS3_REPO = "ps3recomp"


def fetch_json(url):
    request = urllib.request.Request(url, headers={"User-Agent": "nurpkgs3-update"})
    with urllib.request.urlopen(request) as response:
        return json.load(response)


def run(*args):
    return subprocess.check_output(args, text=True).strip()


def archive_hash(owner, repo, revision):
    old_hash = run(
        "nix-prefetch-url",
        "--unpack",
        f"https://github.com/{owner}/{repo}/archive/{revision}.tar.gz",
    ).splitlines()[0]
    return run("nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", old_hash)


def main():
    package = Path(PACKAGE_OVERRIDE) if PACKAGE_OVERRIDE else Path(run("git", "rev-parse", "--show-toplevel")) / "by-name/gt/gt5-recomp/package.nix"
    tag = TAG_OVERRIDE
    if tag is None:
        release = fetch_json(f"https://api.github.com/repos/{OWNER}/{REPO}/releases/latest")
        tag = release["tag_name"]
    refs = run(
        "git",
        "ls-remote",
        f"https://github.com/{OWNER}/{REPO}.git",
        f"refs/tags/{tag}^{{}}",
        f"refs/tags/{tag}",
    ).splitlines()
    refs_by_name = {line.split()[1]: line.split()[0] for line in refs}
    revision = refs_by_name.get(f"refs/tags/{tag}^{{}}", refs_by_name.get(f"refs/tags/{tag}"))
    if revision is None:
        raise RuntimeError(f"could not resolve release tag {tag}")

    pin_url = f"https://raw.githubusercontent.com/{OWNER}/{REPO}/{revision}/GT5/patches/ps3recomp-base.txt"
    request = urllib.request.Request(pin_url, headers={"User-Agent": "nurpkgs3-update"})
    with urllib.request.urlopen(request) as response:
        ps3_revision = response.read().decode().strip()

    content = package.read_text()
    content, version_count = re.subn(
        r'(?m)^  version = "[^"]+";',
        f'  version = "{tag.removeprefix("v")}";',
        content,
        count=1,
    )
    if version_count != 1:
        raise RuntimeError("could not find the package version")

    def replace_pin(owner, repo, revision):
        nonlocal content
        pattern = rf'(repo = "{repo}";\n    rev = ")[^"]+(";\n    hash = ")[^"]+(";)'
        replacement = rf'\g<1>{revision}\g<2>{archive_hash(owner, repo, revision)}\g<3>'
        content, count = re.subn(pattern, replacement, content, count=1)
        if count != 1:
            raise RuntimeError(f"could not find the {repo} source pin")

    replace_pin(OWNER, REPO, revision)
    replace_pin(PS3_OWNER, PS3_REPO, ps3_revision)

    # ps3_unlock.py pins the RPCS3 commit whose key sources the build fetches;
    # move the package's fixed-output pins with it, or the offline unlock fails.
    unlock_url = f"https://raw.githubusercontent.com/{OWNER}/{REPO}/{revision}/GT5/scripts/ps3_unlock.py"
    request = urllib.request.Request(unlock_url, headers={"User-Agent": "nurpkgs3-update"})
    with urllib.request.urlopen(request) as response:
        unlock = response.read().decode()
    key_commit_match = re.search(r'(?m)^KEY_COMMIT = "([0-9a-f]+)"', unlock)
    if key_commit_match is None:
        raise RuntimeError("could not find KEY_COMMIT in ps3_unlock.py")
    key_commit = key_commit_match.group(1)
    key_files = re.findall(r'"([^"]+)":\s*\("([^"]+)",\s*"([0-9a-f]{64})"\)', unlock)
    if not key_files:
        raise RuntimeError("could not find KEY_FILES in ps3_unlock.py")
    for name, path, digest in key_files:
        sri = run("nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", digest)
        pattern = (
            r'(url = "https://raw\.githubusercontent\.com/RPCS3/rpcs3/)[0-9a-f]+'
            r'(/' + re.escape(path) + r'";\n    hash = ")[^"]+(";)'
        )
        content, count = re.subn(
            pattern, rf"\g<1>{key_commit}\g<2>{sri}\g<3>", content, count=1
        )
        if count != 1:
            raise RuntimeError(f"could not find the {name} key source pin")

    package.write_text(content)
    print(
        f"Updated {REPO} to {tag} ({revision}), ps3recomp to {ps3_revision}, "
        f"and its PS3 unlock keys to RPCS3 {key_commit}"
    )


if __name__ == "__main__":
    main()
