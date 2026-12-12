#!/usr/bin/env python3
"""Update usque-app from the newest release tag.

The package pins three lockfiles next to it: the Rust workspace's Cargo.lock
for the sidecars, and the Flutter app's pubspec.lock plus its JSON form, which
is what `flutter.buildFlutterApplication` reads. All three come from the tag,
so they move together with the source.
"""

from __future__ import annotations

import json
import re
import subprocess
import urllib.request
from pathlib import Path


OWNER = "GeorgeXie2333"
REPO = "usque-app"
REPO_URL = f"https://github.com/{OWNER}/{REPO}"
PACKAGE = Path("by-name/us/usque-app/package.nix")
DIR = Path("by-name/us/usque-app")
RAW = f"https://raw.githubusercontent.com/{OWNER}/{REPO}"
TAG_RE = re.compile(r"v(\d+\.\d+\.\d+)")

# Flutter 3.50 asks for this package from its own generated dependency graph,
# but upstream's pubspec.lock predates that and does not list it.
EXTRA_PACKAGE = {
    "dependency": "transitive",
    "description": {
        "name": "listen",
        "sha256": "47501a08016a43fcad79252439d723f50f14f88fa7bfd8a177e0a417e5c9e1f2",
        "url": "https://pub.dev",
    },
    "source": "hosted",
    "version": "1.0.1",
}


def run(*args: str) -> str:
    return subprocess.check_output(args, text=True).strip()


def latest_tag() -> str:
    found = []
    for line in run("git", "ls-remote", "--tags", "--refs", REPO_URL).splitlines():
        ref = line.split("\t", 1)[1].removeprefix("refs/tags/")
        match = TAG_RE.fullmatch(ref)
        if match:
            found.append((tuple(map(int, match.group(1).split("."))), ref))
    if not found:
        raise SystemExit("error: no release tag found")
    return max(found)[1]


def fetch(path: str, tag: str) -> bytes:
    with urllib.request.urlopen(f"{RAW}/{tag}/{path}", timeout=120) as response:
        return response.read()


def sri_hash(tag: str) -> str:
    base32 = run(
        "nix-prefetch-url", "--unpack", f"{REPO_URL}/archive/refs/tags/{tag}.tar.gz"
    ).splitlines()[-1]
    return run("nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", base32)


def main() -> None:
    root = Path(run("git", "rev-parse", "--show-toplevel"))
    package_path = root / PACKAGE
    package_dir = root / DIR
    text = package_path.read_text()

    tag = latest_tag()
    version = tag.removeprefix("v")
    old = re.search(r'(?m)^  version = "([^"]+)";', text)
    if old is None:
        raise SystemExit("error: could not determine the usque-app version")
    old_version = old.group(1)

    text = re.sub(r'(?m)^  version = "[^"]+";', f'  version = "{version}";', text, count=1)
    match = re.search(r"  src = fetchFromGitHub \{.*?\n  \};", text, re.DOTALL)
    if match is None:
        raise SystemExit("error: could not find the source")
    block, count = re.subn(
        r'(?m)^(\s*hash = ")[^"]*(";)', rf"\g<1>{sri_hash(tag)}\g<2>", match.group(0)
    )
    if count != 1:
        raise SystemExit("error: could not update the source hash")
    text = text[: match.start()] + block + text[match.end() :]
    package_path.write_text(text)

    (package_dir / "Cargo.lock").write_bytes(fetch("Cargo.lock", tag))
    pubspec = fetch("apps/usque_gui/pubspec.lock", tag)
    (package_dir / "pubspec.lock").write_bytes(pubspec)

    lock = json.loads(
        subprocess.run(
            ["yq", "eval", "--input-format=yaml", "--output-format=json", "--indent=2", "-"],
            input=pubspec.decode(),
            capture_output=True,
            text=True,
            check=True,
        ).stdout
    )
    packages = lock["packages"]
    if "listen" not in packages:
        packages = dict(sorted({**packages, "listen": EXTRA_PACKAGE}.items()))
        lock["packages"] = packages
    (package_dir / "pubspec.lock.json").write_text(json.dumps(lock, indent=2) + "\n")

    print(f"usque-app: {old_version} -> {version} ({tag})")


if __name__ == "__main__":
    main()
