#!/usr/bin/env python3
"""Update leaf package."""

import base64
import hashlib
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent.parent / "scripts"))

from updater import (
    fetch_github_latest_release,
    fetch_text,
    hex_to_sri,
    load_hashes,
    save_if_changed,
    should_update,
)

SCRIPT_DIR = Path(__file__).parent
HASHES_FILE = SCRIPT_DIR / "hashes.json"

# Release asset triple to nix system.
TARGETS = {
    "aarch64-apple-darwin": "aarch64-darwin",
    "aarch64-unknown-linux-gnu": "aarch64-linux",
    "x86_64-apple-darwin": "x86_64-darwin",
    "x86_64-unknown-linux-gnu": "x86_64-linux",
}


def fetch_checksums(version: str) -> dict[str, str]:
    text = fetch_text(
        f"https://github.com/DeepanshuMishraa/leaf/releases/download/v{version}/SHA256SUMS"
    )
    hashes: dict[str, str] = {}
    for line in text.splitlines():
        parts = line.split()
        if len(parts) != 2:
            continue
        sha256_hash, filename = parts
        match = re.fullmatch(r"leaf-(.+)\.tar\.gz", filename)
        if match and match.group(1) in TARGETS:
            hashes[TARGETS[match.group(1)]] = hex_to_sri(sha256_hash)
    missing = set(TARGETS.values()) - set(hashes)
    if missing:
        raise ValueError(f"Missing leaf checksums for {sorted(missing)}")
    return {system: hashes[system] for system in sorted(hashes)}


def fetch_plugin_hash(version: str) -> str:
    """SRI hash of the Rex plugin at the tag, which the tarball does not ship."""
    text = fetch_text(
        f"https://raw.githubusercontent.com/DeepanshuMishraa/leaf/v{version}/lua/leaf/init.lua"
    )
    digest = hashlib.sha256(text.encode("utf-8")).digest()
    return "sha256-" + base64.b64encode(digest).decode("ascii")


def main() -> None:
    data = load_hashes(HASHES_FILE)
    current = data["version"]
    latest = fetch_github_latest_release("DeepanshuMishraa", "leaf")
    print(f"Current: {current}, Latest: {latest}")

    version = latest if should_update(current, latest) else current
    hashes = fetch_checksums(version)
    rex_plugin = fetch_plugin_hash(version)

    updated = {"version": version, "hashes": hashes, "rexPlugin": rex_plugin}
    if not save_if_changed(HASHES_FILE, updated):
        print("Already up to date")
        return

    if version != current:
        print(f"Updated leaf to {version}")
    else:
        print(f"Repaired drifted hashes for leaf {version}")


if __name__ == "__main__":
    main()
