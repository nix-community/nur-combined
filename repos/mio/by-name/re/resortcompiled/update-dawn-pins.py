#!/usr/bin/env python3
import json
import re
import subprocess
import sys
import urllib.parse
import urllib.request
from pathlib import Path


BINDINGS = {
    "dawnEglRegistrySrc": "third_party/EGL-Registry/src",
    "dawnOpenGLRegistrySrc": "third_party/OpenGL-Registry/src",
    "dawnSpirvHeadersSrc": "third_party/spirv-headers/src",
    "dawnSpirvToolsSrc": "third_party/spirv-tools/src",
    "dawnVulkanHeadersSrc": "third_party/vulkan-headers/src",
    "dawnVulkanUtilityLibrariesSrc": "third_party/vulkan-utility-libraries/src",
}


def fetch_text(url):
    request = urllib.request.Request(url, headers={"User-Agent": "nurpkgs-update"})
    with urllib.request.urlopen(request) as response:
        return response.read().decode("utf-8")


def prefetch_hash(url):
    output = subprocess.run(
        ["nix", "store", "prefetch-file", "--unpack", "--json", url],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    return json.loads(output)["hash"]


def pin_block(text, binding):
    pattern = re.compile(
        rf"(?ms)^  {binding} = fetchFromGitHub \{{\n(.*?)^  \}};"
    )
    match = pattern.search(text)
    if not match:
        raise SystemExit(f"Could not find {binding} in package.nix")
    return match


def replace_pin(text, binding, rev, new_hash=None):
    match = pin_block(text, binding)
    block = match.group(0)
    block, count = re.subn(r'rev = "[0-9a-f]{40}";', f'rev = "{rev}";', block, count=1)
    if count != 1:
        raise SystemExit(f"Could not update {binding}.rev")
    if new_hash is not None:
        block, count = re.subn(
            r'hash = "sha256-[^"]+";', f'hash = "{new_hash}";', block, count=1
        )
        if count != 1:
            raise SystemExit(f"Could not update {binding}.hash")
    return text[: match.start()] + block + text[match.end() :]


def current_rev(text, binding):
    match = pin_block(text, binding)
    rev = re.search(r'rev = "([0-9a-f]{40})";', match.group(0))
    if not rev:
        raise SystemExit(f"Could not read {binding}.rev")
    return rev.group(1)


def current_dawn_rev(text):
    match = re.search(r'^  dawnRev = "([0-9a-f]{40})";', text, re.MULTILINE)
    if not match:
        raise SystemExit("Could not read dawnRev")
    return match.group(1)


def replace_dawn_pin(text, rev, new_hash):
    text, count = re.subn(
        r'^  dawnRev = "[0-9a-f]{40}";',
        f'  dawnRev = "{rev}";',
        text,
        count=1,
        flags=re.MULTILINE,
    )
    if count != 1:
        raise SystemExit("Could not update dawnRev")
    match = pin_block(text, "dawnSrc")
    block = match.group(0)
    block, count = re.subn(
        r'hash = "sha256-[^"]+";', f'hash = "{new_hash}";', block, count=1
    )
    if count != 1:
        raise SystemExit("Could not update dawnSrc.hash")
    return text[: match.start()] + block + text[match.end() :]


def source_url(text, binding):
    match = pin_block(text, binding)
    owner = re.search(r'owner = "([^"]+)";', match.group(0))
    repo = re.search(r'repo = "([^"]+)";', match.group(0))
    if not owner or not repo:
        raise SystemExit(f"Could not read {binding}.owner/repo")
    return owner.group(1), repo.group(1)


def deps_rev(text, path):
    marker = f"'{path}': {{"
    start = text.find(marker)
    if start < 0:
        raise SystemExit(f"Could not find Dawn DEPS entry for {path}")
    match = re.search(r"@([0-9a-f]{40})", text[start : start + 4096])
    if not match:
        raise SystemExit(f"Could not read Dawn DEPS revision for {path}")
    return match.group(1)


def main():
    if len(sys.argv) != 3:
        raise SystemExit("usage: update-dawn-pins.py PACKAGE_NIX WIICOMPILED")
    package_path = Path(sys.argv[1])
    wiicompiled = Path(sys.argv[2])
    text = package_path.read_text(encoding="utf-8")

    cmake = (wiicompiled / "aurora-main/CMakeLists.txt").read_text(encoding="utf-8")
    version = re.search(r'set\(AURORA_DAWN_VERSION "([^"]+)"', cmake)
    if not version:
        raise SystemExit("Could not find AURORA_DAWN_VERSION in Aurora CMakeLists.txt")
    version = version.group(1)

    release_url = (
        "https://api.github.com/repos/theofficialgman/dawn-build/releases/tags/"
        + urllib.parse.quote(version, safe="")
    )
    release = json.loads(fetch_text(release_url))
    dawn_rev = re.search(r"google/dawn` ref `([0-9a-f]{40})`", release.get("body", ""))
    if not dawn_rev:
        raise SystemExit(f"Could not find the Dawn revision for {version}")
    dawn_rev = dawn_rev.group(1)

    if current_dawn_rev(text) != dawn_rev:
        owner, repo = source_url(text, "dawnSrc")
        new_hash = prefetch_hash(f"https://github.com/{owner}/{repo}/archive/{dawn_rev}.tar.gz")
        text = replace_dawn_pin(text, dawn_rev, new_hash)

    deps = fetch_text(f"https://raw.githubusercontent.com/google/dawn/{dawn_rev}/DEPS")
    for binding, path in BINDINGS.items():
        rev = deps_rev(deps, path)
        if current_rev(text, binding) != rev:
            owner, repo = source_url(text, binding)
            new_hash = prefetch_hash(f"https://github.com/{owner}/{repo}/archive/{rev}.tar.gz")
            text = replace_pin(text, binding, rev, new_hash)

    package_path.write_text(text, encoding="utf-8")


if __name__ == "__main__":
    main()
