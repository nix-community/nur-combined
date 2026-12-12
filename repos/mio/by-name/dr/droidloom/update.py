#!/usr/bin/env python3
# Update droidloom's host source and the prebuilt Android packages.
#
# The host source is the newest stable release tag (v<base>-<build>). Upstream
# publishes the Android image for each tag as an asset on the rolling
# `packages` release, named after the same version. Keep the two in sync.
import json
import os
import re
import subprocess
import sys
from pathlib import Path

REPO = "https://github.com/denialwm/droidloom.git"
DOWNLOADS = "https://github.com/denialwm/droidloom/releases/download/packages"
IMAGE_NAME = "droidloom-image-{tag}-x86_64.pkg.tar.zst"
TAG_RE = r"v(\d+\.\d+\.\d+)-(\d+)"


# Some hosts preload an allocator debug runtime (Scudo) through LD_PRELOAD,
# which makes the hardened nix binaries abort while they add store paths.
CHILD_ENV = {k: v for k, v in os.environ.items() if k != "LD_PRELOAD"}


def run(cmd):
    return subprocess.check_output(cmd, text=True, env=CHILD_ENV).strip()


def latest_tag():
    """The newest stable version tag, e.g. v0.1.0-64."""
    found = []
    for line in run(["git", "ls-remote", "--tags", "--refs", REPO]).splitlines():
        ref = line.split("\t", 1)[1].removeprefix("refs/tags/")
        match = re.fullmatch(TAG_RE, ref)
        if match:
            found.append((tuple(map(int, match.group(1).split("."))), int(match.group(2)), ref))
    if not found:
        raise SystemExit("error: no stable version tag found")
    return max(found)[2]


def prefetch(url, unpack):
    cmd = ["nix-prefetch-url"] + (["--unpack"] if unpack else []) + [url]
    raw = run(cmd).splitlines()[-1]
    return run(["nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", raw])


def replace_block(content, pattern, updates):
    """Rewrite attrs inside the first block matching `pattern`."""
    m = re.search(pattern, content, re.DOTALL)
    if not m:
        raise SystemExit(f"error: could not find block /{pattern}/ in package.nix")
    block = m.group(0)
    for attr, value in updates.items():
        block, n = re.subn(
            rf'(?m)^(\s*{attr}\s*=\s*)"[^"]+"',
            rf'\g<1>"{value}"',
            block,
            count=1,
        )
        if n != 1:
            raise SystemExit(f"error: could not update {attr} in block /{pattern}/")
    return content[: m.start()] + block + content[m.end():]


def main():
    try:
        repo_root = Path(run(["git", "rev-parse", "--show-toplevel"]))
    except subprocess.CalledProcessError:
        repo_root = Path(__file__).resolve().parents[3]
    pkg_nix = repo_root / "by-name/dr/droidloom/package.nix"
    content = pkg_nix.read_text(encoding="utf-8")

    tag = latest_tag()
    version = tag.removeprefix("v")
    image = IMAGE_NAME.format(tag=version)
    image_url = f"{DOWNLOADS}/{image}"
    image_prefetch = ["nix", "store", "prefetch-file", "--json"]
    pinned_image = re.search(
        rf'url = "{re.escape(image_url)}";\s*hash = "(sha256-[^"]+)";', content
    )
    if pinned_image:
        image_prefetch.extend(["--expected-hash", pinned_image.group(1)])
    image_fetch = json.loads(run(image_prefetch + [image_url]))
    image_info = run(["tar", "--zstd", "--occurrence", "-xOf", image_fetch["storePath"], ".PKGINFO"])
    base_dependency = re.search(r"(?m)^depend = droidloom-base=([\d.]+-\d+)$", image_info)
    if not base_dependency:
        raise SystemExit(f"error: {image} does not declare its droidloom-base version")
    base_asset = f"droidloom-base-{base_dependency.group(1)}-x86_64.pkg.tar.zst"

    old = re.search(r'(?m)^\s*version = "([^"]+)";', content)
    old_version = old.group(1) if old else None
    old_image = re.search(r'droidloom-image-[\d.]+-\d+-x86_64\.pkg\.tar\.zst', content)
    old_image = old_image.group(0) if old_image else None

    print(f"Source: {old_version} -> {version}")
    print(f"Image:  {old_image} -> {image}")

    content, n = re.subn(
        r'(?m)^(\s*version = )"[^"]+"',
        rf'\g<1>"{version}"',
        content,
        count=1,
    )
    if n != 1:
        raise SystemExit("error: could not update version in package.nix")
    if old_version != version:
        src_hash = prefetch(f"https://github.com/denialwm/droidloom/archive/refs/tags/{tag}.tar.gz", True)
        content = replace_block(
            content,
            r"src = fetchFromGitHub \{.*?\n  \};",
            {"hash": src_hash},
        )
    content = re.sub(
        r"(host source tag )v[\d.]+-\d+(, image )[\d.]+-\d+",
        rf"\g<1>{tag}\g<2>{version}",
        content,
        count=1,
    )

    if old_image != image:
        content = replace_block(
            content,
            r"imagePackage = fetchurl \{.*?\n  \};",
            {"url": image_url, "hash": image_fetch["hash"]},
        )

    if base_asset not in content:
        base_url = f"{DOWNLOADS}/{base_asset}"
        content = replace_block(
            content,
            r"basePackage = fetchurl \{.*?\n  \};",
            {"url": base_url, "hash": prefetch(base_url, False)},
        )

    pkg_nix.write_text(content, encoding="utf-8")
    print(f"Successfully updated droidloom to {version} (image {version}, base {base_dependency.group(1)})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
