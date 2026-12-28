#!/usr/bin/env python3
"""Update steamac and the coupled source and release DMG hashes."""

from __future__ import annotations

import argparse
import base64
import json
import re
import subprocess
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

PKG = Path("by-name/st/steamac/package.nix")
LIBKRUN_PKG = Path("by-name/st/steamac/libkrun.nix")
RELEASE_FEED = "https://github.com/fxgl/steamac/releases.atom"
SOURCE_URL = "https://github.com/fxgl/steamac/archive/refs/tags/v{version}.tar.gz"
RELEASE_DMG_URL = (
    "https://github.com/fxgl/steamac/releases/download/"
    "v{version}/FX-Steam-Launcher-{version}.dmg"
)


def run(cmd: list[str], cwd: Path) -> str:
    return subprocess.run(
        cmd,
        cwd=cwd,
        check=True,
        text=True,
        capture_output=True,
    ).stdout


def repo_root() -> Path:
    return Path(run(["git", "rev-parse", "--show-toplevel"], Path.cwd()).strip())


def latest_version() -> str:
    request = urllib.request.Request(
        RELEASE_FEED, headers={"User-Agent": "nurpkgs-steamac-updater"}
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        feed = ET.fromstring(response.read())
    namespace = {"atom": "http://www.w3.org/2005/Atom"}
    entry = feed.find("atom:entry", namespace)
    if entry is None:
        raise SystemExit("error: no releases found in the steamac Atom feed")
    title = entry.findtext("atom:title", namespaces=namespace)
    if not title:
        raise SystemExit("error: latest steamac release has no title")
    match = re.search(r"(\d+\.\d+\.\d+)", title)
    if not match:
        raise SystemExit(f"error: could not parse a version from release title {title!r}")
    return match.group(1)


def prefetch_file(url: str, root: Path, *, unpack: bool = False) -> dict[str, str]:
    args = ["nix", "store", "prefetch-file", "--json", "--hash-type", "sha256"]
    if unpack:
        args.append("--unpack")
    args.append(url)
    return json.loads(run(args, root))


def sri_hash(url: str, root: Path, *, unpack: bool = False) -> str:
    return prefetch_file(url, root, unpack=unpack)["hash"]


def sri_from_hex(hash_value: str) -> str:
    digest = bytes.fromhex(hash_value)
    return "sha256-" + base64.b64encode(digest).decode("ascii")


def set_string(text: str, name: str, value: str) -> str:
    updated, count = re.subn(
        rf'(?m)^(  {re.escape(name)} = )"[^"]+";',
        lambda match: f'{match.group(1)}"{value}";',
        text,
        count=1,
    )
    if count != 1:
        raise SystemExit(f"error: could not update {name}")
    return updated


def set_version(text: str, version: str) -> str:
    updated, count = re.subn(
        r'(?m)^(  version = )"[^"]+";',
        lambda match: f'{match.group(1)}"{version}";',
        text,
        count=1,
    )
    if count != 1:
        raise SystemExit("error: could not update steamac version")
    return updated


def set_block_hash(text: str, block_name: str, hash_value: str) -> str:
    block = re.search(
        rf"(?ms)^  {re.escape(block_name)} = (?:fetchFromGitHub|fetchurl) \{{.*?^  \}};",
        text,
    )
    if block is None:
        raise SystemExit(f"error: could not find steamac {block_name} block")
    section = block.group(0)
    section, count = re.subn(
        r'(?m)^(    hash = )"[^"]+";',
        lambda match: f'{match.group(1)}"{hash_value}";',
        section,
        count=1,
    )
    if count != 1:
        raise SystemExit(f"error: could not update steamac {block_name} hash")
    return text[: block.start()] + section + text[block.end() :]


def refresh_fod_hash(root: Path, attr: str, rel_path: Path) -> str:
    build = subprocess.run(
        ["nix", "build", f".#steamac.{attr}", "--no-link"],
        cwd=root,
        text=True,
        capture_output=True,
    )
    if build.returncode == 0:
        return "unchanged"
    output = build.stdout + build.stderr
    mismatch = re.search(
        r"hash mismatch in fixed-output derivation .*?\n\s*specified:\s+(sha256-[A-Za-z0-9+/=]+)\n\s*got:\s+(sha256-[A-Za-z0-9+/=]+)",
        output,
    )
    if mismatch is None:
        raise SystemExit(
            f"error: could not build steamac {attr}:\n{output}"
        )
    old_hash, new_hash = mismatch.group(1), mismatch.group(2)
    path = root / rel_path
    text = path.read_text(encoding="utf-8")
    if f'"{old_hash}"' not in text:
        raise SystemExit(f"error: {rel_path} does not contain {old_hash}")
    path.write_text(text.replace(f'"{old_hash}"', f'"{new_hash}"', 1), encoding="utf-8")
    verify = subprocess.run(
        ["nix", "build", f".#steamac.{attr}", "--no-link"],
        cwd=root,
        text=True,
        capture_output=True,
    )
    if verify.returncode != 0:
        raise SystemExit(
            f"error: steamac {attr} still fails after updating {rel_path}:\n"
            f"{verify.stdout}{verify.stderr}"
        )
    print(f"{attr}: {new_hash}")
    return new_hash


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", help="release version to pin instead of the latest release")
    args, unknown = parser.parse_known_args()
    if unknown:
        parser.error(f"unrecognized arguments: {' '.join(unknown)}")

    root = repo_root()
    package = root / PKG
    original = package.read_text(encoding="utf-8")
    version = args.version or latest_version()

    text = set_version(original, version)
    source = prefetch_file(SOURCE_URL.format(version=version), root, unpack=True)
    source_hash = source["hash"]
    source_path = Path(source["storePath"])
    text = set_block_hash(text, "src", source_hash)
    dmg_hash = sri_hash(RELEASE_DMG_URL.format(version=version), root)
    text = set_block_hash(text, "releaseDmg", dmg_hash)

    # The launcher build pins libkrun and the patched rutabaga_gfx crate inside
    # the steamac source. Keep those pins and the vendored Cargo hash in step.
    build_sh = (source_path / "host/libkrun/build.sh").read_text(encoding="utf-8")

    def build_var(name: str) -> str:
        match = re.search(rf"(?m)^{re.escape(name)}=([^\s]+)", build_sh)
        if match is None:
            raise SystemExit(f"error: could not find {name} in host/libkrun/build.sh")
        return match.group(1)

    libkrun_version = build_var("TAG").removeprefix("v")
    libkrun_hash = sri_hash(
        f"https://github.com/libkrun/libkrun/archive/refs/tags/v{libkrun_version}.tar.gz",
        root,
        unpack=True,
    )
    text = set_string(text, "libkrunVersion", libkrun_version)
    text = set_block_hash(text, "libkrunSrc", libkrun_hash)

    rutabaga_version = build_var("RUTABAGA_VERSION")
    rutabaga_hash = sri_from_hex(build_var("RUTABAGA_SHA256"))
    libkrun_path = root / LIBKRUN_PKG
    libkrun_text = libkrun_path.read_text(encoding="utf-8")
    libkrun_text = set_string(libkrun_text, "rutabagaVersion", rutabaga_version)
    libkrun_text = set_block_hash(libkrun_text, "rutabagaSrc", rutabaga_hash)
    libkrun_path.write_text(libkrun_text, encoding="utf-8")

    if text != original:
        package.write_text(text, encoding="utf-8")
    refresh_fod_hash(root, "virglrendererSrc", Path("by-name/st/steamac/virglrenderer-src.nix"))
    refresh_fod_hash(root, "libkrun.cargoDeps", LIBKRUN_PKG)
    refresh_fod_hash(root, "swiftpmDeps", Path("by-name/st/steamac/swiftpm-deps.nix"))
    print(f"steamac: {version}")
    print(f"source: {source_hash}")
    print(f"release DMG: {dmg_hash}")
    print(f"libkrun: {libkrun_version}")
    print(f"libkrun source: {libkrun_hash}")
    print(f"rutabaga_gfx: {rutabaga_version} {rutabaga_hash}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
