#!/usr/bin/env python3
"""Update LYNX SHARE to the latest upstream tag, plus its JUCE/ONNX Runtime pins.

LYNX SHARE only publishes prerelease tags (vX.Y.Z-alpha, vX.Y.Z-beta), so follow
the newest version tag and keep the tag suffix in `version`.
"""

from __future__ import annotations

import re
import subprocess
import urllib.request
from pathlib import Path


ROOT = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip())
PACKAGE = ROOT / "by-name/ly/lynx-share/package.nix"
UPSTREAM = "https://github.com/Ka1-S/LYNX-SHARE"


def run(*args: str) -> str:
    return subprocess.check_output(args, cwd=ROOT, text=True).strip()


def sri_hash(url: str, *, unpack: bool = True) -> str:
    args = ["nix-prefetch-url"]
    if unpack:
        args.append("--unpack")
    args.append(url)
    base32 = run(*args).splitlines()[-1]
    return run("nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", base32)


def replace_pin(source: str, name: str, value: str) -> str:
    pattern = rf'({re.escape(name)}\s*=\s*)"[^"]+";'
    updated, count = re.subn(pattern, rf'\g<1>"{value}";', source)
    if count != 1:
        raise RuntimeError(f"expected exactly one {name} pin in package.nix")
    return updated


def latest_tag() -> str:
    out = run("git", "ls-remote", "--tags", f"{UPSTREAM}.git")
    tags = []
    for line in out.splitlines():
        parts = line.split()
        if len(parts) < 2 or not parts[1].startswith("refs/tags/"):
            continue
        tag = parts[1][len("refs/tags/") :]
        if tag.endswith("^{}"):
            continue
        tags.append(tag)
    if not tags:
        raise RuntimeError("no upstream tags found")

    def tag_key(tag: str) -> tuple:
        base = tag.lstrip("v")
        m = re.match(r"^(\d+(?:\.\d+)*)(?:-(.*))?$", base)
        if not m:
            return ((), ())
        numbers = tuple(int(part) for part in m.group(1).split("."))
        suffix = m.group(2) or ""
        # Stable ("") sorts after its prereleases.
        rank = {"": 3, "rc": 2, "beta": 1, "alpha": 0}.get(suffix.split(".")[0].lower(), 0)
        return (numbers, (rank, suffix))

    return max(tags, key=tag_key)


def github_file(tag: str, path: str) -> str:
    url = f"https://raw.githubusercontent.com/Ka1-S/LYNX-SHARE/{tag}/{path}"
    request = urllib.request.Request(url, headers={"User-Agent": "nix-update-lynx-share"})
    with urllib.request.urlopen(request) as response:
        return response.read().decode()


def main() -> None:
    tag = latest_tag()
    version = tag.lstrip("v")

    cmake = github_file(tag, "CMakeLists.txt")
    project_match = re.search(r"project\(LYNX VERSION ([0-9.]+)", cmake)
    if not project_match:
        raise RuntimeError("could not find LYNX's project version in CMakeLists.txt")
    upstream_version = project_match.group(1)
    if not version.startswith(upstream_version):
        raise RuntimeError(
            f"tag {tag} does not match the CMakeLists.txt version {upstream_version}"
        )

    juce_match = re.search(
        r"FetchContent_Declare\(\s*JUCE\s+.*?GIT_TAG\s+([0-9.]+)",
        cmake,
        re.DOTALL,
    )
    if not juce_match:
        raise RuntimeError("could not find JUCE's GIT_TAG in CMakeLists.txt")
    juce_version = juce_match.group(1)

    ort_script = github_file(tag, "scripts/fetch-onnxruntime.sh")
    ort_version_match = re.search(r"^VERSION=([0-9.]+)$", ort_script, re.MULTILINE)
    ort_hash_match = re.search(r"^NUGET_SHA=([0-9a-f]{64})$", ort_script, re.MULTILINE)
    if not ort_version_match or not ort_hash_match:
        raise RuntimeError("could not find ONNX Runtime's version and NuGet hash")
    ort_version = ort_version_match.group(1)
    ort_hex_hash = ort_hash_match.group(1)
    ort_sri = run("nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", ort_hex_hash)

    package = PACKAGE.read_text()
    package = replace_pin(package, "version", version)
    package, src_count = re.subn(
        r'(src = fetchFromGitHub \{\n(?:.*\n)*?    hash = )"[^"]+";',
        rf'\g<1>"{sri_hash(f"{UPSTREAM}/archive/refs/tags/{tag}.tar.gz")}";',
        package,
        count=1,
    )
    if src_count != 1:
        raise RuntimeError("could not find the LYNX SHARE source hash in package.nix")
    package = replace_pin(package, "juceVersion", juce_version)
    package = replace_pin(
        package,
        "juceHash",
        sri_hash(f"https://github.com/juce-framework/JUCE/archive/refs/tags/{juce_version}.tar.gz"),
    )
    package = replace_pin(package, "onnxRuntimeVersion", ort_version)
    package = replace_pin(package, "onnxRuntimeHash", ort_sri)
    PACKAGE.write_text(package)


if __name__ == "__main__":
    main()
