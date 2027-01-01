#!/usr/bin/env python3
"""Update claude-code to the newest npm release that still ships cli.js.

Newer releases only contain a precompiled Bun AOT binary, which has no
JavaScript source to compile, so those versions cannot be packaged here.
"""
import hashlib
import io
import json
import re
import subprocess
import sys
import tarfile
import urllib.request
from pathlib import Path

PACKAGE = "@anthropic-ai/claude-code"
REGISTRY = "https://registry.npmjs.org"


def repo_root() -> Path:
    return Path(
        subprocess.check_output(
            ["git", "rev-parse", "--show-toplevel"],
            stderr=subprocess.DEVNULL,
            text=True,
        ).strip()
    )


def version_key(version: str) -> tuple:
    parts = []
    for part in version.split("."):
        m = re.match(r"\d+", part)
        if not m:
            return ()
        parts.append(int(m.group(0)))
    return tuple(parts)


def fetch(tarball: str) -> bytes:
    with urllib.request.urlopen(tarball) as response:
        return response.read()


def has_cli_js(data: bytes) -> bool:
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tar:
        return "package/cli.js" in tar.getnames()


def to_sri(data: bytes) -> str:
    digest = hashlib.sha256(data).hexdigest()
    return subprocess.check_output(
        [
            "nix",
            "hash",
            "convert",
            "--hash-algo",
            "sha256",
            "--to",
            "sri",
            digest,
        ],
        text=True,
    ).strip()


def latest_js_version(current: str) -> tuple[str, str]:
    with urllib.request.urlopen(f"{REGISTRY}/{PACKAGE}") as response:
        registry = json.load(response)
    versions = [
        v
        for v in registry["versions"]
        if "-" not in v and version_key(v) != ()
    ]
    versions.sort(key=version_key, reverse=True)
    for version in versions:
        if version == current:
            return version, current
        tarball = registry["versions"][version]["dist"]["tarball"]
        data = fetch(tarball)
        if has_cli_js(data):
            return version, to_sri(data)
    raise RuntimeError("No release with cli.js found")


def main() -> int:
    package = repo_root() / "by-name/cl/claude-code/package.nix"
    content = package.read_text(encoding="utf-8")

    current_match = re.search(r'(?m)^  version = "([^"]+)";', content)
    if not current_match:
        print("Error: could not find version in package.nix", file=sys.stderr)
        return 1
    current = current_match.group(1)

    target = sys.argv[1] if len(sys.argv) > 1 else None
    if target is None:
        target, sri = latest_js_version(current)
    else:
        with urllib.request.urlopen(
            f"{REGISTRY}/{PACKAGE}/{target}"
        ) as response:
            meta = json.load(response)
        data = fetch(meta["dist"]["tarball"])
        if not has_cli_js(data):
            print(
                f"Error: release {target} has no package/cli.js to compile",
                file=sys.stderr,
            )
            return 1
        sri = to_sri(data)

    print(f"Current version: {current}")
    print(f"Target version:  {target}")

    if target == current:
        print("claude-code is already up to date.")
        return 0

    content, n_version = re.subn(
        r'(?m)^(  version = )"[^"]+";', rf'\g<1>"{target}";', content, count=1
    )
    content, n_hash = re.subn(
        r'(?m)^(\s*hash = )"[^"]+";', rf'\g<1>"{sri}";', content, count=1
    )
    if (n_version, n_hash) != (1, 1):
        raise RuntimeError("Failed to update version/hash in package.nix")

    package.write_text(content, encoding="utf-8")
    print(f"Updated claude-code to {target}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
