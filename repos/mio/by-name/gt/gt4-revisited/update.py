#!/usr/bin/env python3
"""Update GT4 Revisited to its latest tagged release."""

from __future__ import annotations

import json
import re
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

REPOSITORY = "matt-pulsipher/GT4-revisited"
PACKAGE = Path("by-name/gt/gt4-revisited/package.nix")


def run(argv: list[str]) -> str:
    result = subprocess.run(argv, capture_output=True, text=True)
    if result.returncode != 0:
        raise SystemExit(f"{' '.join(argv)} failed:\n{result.stderr or result.stdout}")
    return result.stdout


def raw_file(path: str, rev: str, repository: str = REPOSITORY) -> str:
    request = urllib.request.Request(
        f"https://raw.githubusercontent.com/{repository}/{rev}/{path}",
        headers={"User-Agent": "gt4-revisited-nix-updater"},
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read().decode("utf-8")


def submodule_pin(path: str, tag: str) -> tuple[str, str, str]:
    with tempfile.TemporaryDirectory() as checkout:
        run(["git", "init", "-q", checkout])
        run(
            [
                "git",
                "-C",
                checkout,
                "fetch",
                "-q",
                "--depth=1",
                f"https://github.com/{REPOSITORY}.git",
                f"refs/tags/{tag}",
            ]
        )
        entry = run(["git", "-C", checkout, "ls-tree", "FETCH_HEAD", path]).strip()
    fields = entry.split()
    if len(fields) < 3 or fields[0] != "160000" or fields[1] != "commit":
        raise SystemExit(f"update.py: could not find submodule {path}")
    rev = fields[2]
    gitmodules = raw_file(".gitmodules", tag)
    match = re.search(
        rf'\[submodule "[^"]+"\]\s*path = {re.escape(path)}\s*url = (\S+)', gitmodules
    )
    if not match:
        raise SystemExit(f"update.py: could not read submodule URL for {path}")
    url = match.group(1).removesuffix(".git")
    repo_match = re.search(r"github\.com/([^/]+)/([^/]+)$", url)
    if not repo_match:
        raise SystemExit(f"update.py: unexpected submodule URL {url!r}")
    return repo_match.group(1), repo_match.group(2), rev


def prefetch_git_sri(url: str, rev: str) -> str:
    result = run(
        ["nix-prefetch-git", "--quiet", "--url", url, "--rev", rev, "--fetch-submodules"]
    )
    return json.loads(result)["hash"]


def prefetch_archive_sri(url: str) -> str:
    return json.loads(
        run(["nix", "store", "prefetch-file", "--unpack", "--json", "--hash-type", "sha256", url])
    )["hash"]


def declaration(cmake: str, name: str) -> str:
    match = re.search(rf"FetchContent_Declare\(\s*{name}\b(.*?)\)", cmake, re.S)
    if not match:
        raise SystemExit(f"update.py: could not find FetchContent_Declare({name})")
    return match.group(1)


def split_github(url: str) -> tuple[str, str]:
    match = re.match(r"https://github\.com/([^/]+)/([^/]+?)(?:\.git)?$", url.strip())
    if not match:
        raise SystemExit(f"update.py: unexpected GitHub URL {url!r}")
    return match.group(1), match.group(2)


def github_pin(cmake: str, name: str) -> tuple[str, str, str]:
    body = declaration(cmake, name)
    repository = re.search(r"GIT_REPOSITORY\s+(\S+)", body)
    tag = re.search(r"GIT_TAG\s+(\S+)", body)
    if not repository or not tag:
        raise SystemExit(f"update.py: could not read {name}'s repository and tag")
    owner, repo = split_github(repository.group(1))
    return owner, repo, tag.group(1)


def url_pin(cmake: str, name: str) -> str:
    body = declaration(cmake, name)
    url = re.search(r"\bURL\s+(\S+)", body)
    if not url:
        raise SystemExit(f"update.py: could not read {name}'s URL")
    return url.group(1)


def replace_once(text: str, pattern: str, replacement: str) -> str:
    updated, count = re.subn(pattern, replacement, text, count=1)
    if count != 1:
        raise SystemExit(f"update.py: could not match {pattern!r} in {PACKAGE}")
    return updated


def set_github_block(
    text: str, attr: str, owner: str, repo: str, tag: str, hash_value: str
) -> str:
    pattern = (
        rf'(?ms)(  {attr} = fetchFromGitHub \{{\n    owner = ")[^"]+(";\n'
        rf'    repo = ")[^"]+(";\n    tag = ")[^"]+(";\n    hash = ")[^"]+(";)'
    )
    return replace_once(
        text,
        pattern,
        rf"\g<1>{owner}\g<2>{repo}\g<3>{tag}\g<4>{hash_value}\g<5>",
    )


def latest_tag() -> str:
    output = run(
        ["git", "ls-remote", "--tags", "--refs", f"https://github.com/{REPOSITORY}.git"]
    )
    tags = [
        line.split("\t", 1)[1].removeprefix("refs/tags/")
        for line in output.splitlines()
        if "\trefs/tags/" in line
    ]
    releases = [tag for tag in tags if re.fullmatch(r"v\d+\.\d+\.\d+", tag)]
    if not releases:
        raise SystemExit(f"no vX.Y.Z release tag found for {REPOSITORY}")
    return max(releases, key=lambda tag: tuple(map(int, tag[1:].split("."))))


def main() -> None:
    root = Path(run(["git", "rev-parse", "--show-toplevel"]).strip())
    package = root / PACKAGE
    target = sys.argv[1] if len(sys.argv) > 1 else latest_tag()
    if not re.fullmatch(r"v\d+\.\d+\.\d+", target):
        raise SystemExit(f"not a vX.Y.Z release tag: {target}")
    version = target.removeprefix("v")

    source_hash = prefetch_git_sri(f"https://github.com/{REPOSITORY}.git", target)

    engine_owner, engine_repo, engine_rev = submodule_pin("engine/gt3r", target)
    engine_repository = f"{engine_owner}/{engine_repo}"
    dependencies = raw_file("cmake/Dependencies.cmake", engine_rev, engine_repository)
    retro = raw_file("cmake/RetroAchievements.cmake", engine_rev, engine_repository)
    speex_cmake = raw_file("cmake/Speex.cmake", target)

    lua_url = url_pin(dependencies, "lua")
    lua_hash = prefetch_archive_sri(lua_url)

    retro_body = declaration(retro, "rcheevos")
    retro_match = re.search(
        r"URL\s+https://codeload\.github\.com/([^/]+)/([^/]+)/tar\.gz/([0-9a-f]{40})\s*#\s*(\S+)",
        retro_body,
    )
    if not retro_match:
        raise SystemExit("update.py: could not read rcheevos' rev and version")
    retro_owner, retro_repo, retro_rev, retro_version = retro_match.groups()
    retro_hash = prefetch_archive_sri(
        f"https://github.com/{retro_owner}/{retro_repo}/archive/{retro_rev}.tar.gz"
    )

    git_pins = {}
    for attr, name, cmake in [
        ("libchdr", "libchdr", dependencies),
        ("speex", "speex", speex_cmake),
        ("zlibSrc", "zlib", dependencies),
        ("zstdSrc", "zstd_upstream", dependencies),
        ("glslangSrc", "glslang", dependencies),
        ("spirvCrossSrc", "spirv_cross", dependencies),
    ]:
        owner, repo, tag = github_pin(cmake, name)
        hash_value = prefetch_archive_sri(
            f"https://github.com/{owner}/{repo}/archive/refs/tags/{tag}.tar.gz"
        )
        git_pins[attr] = (owner, repo, tag, hash_value)

    text = package.read_text(encoding="utf-8")
    text = replace_once(text, r'(?m)^  version = "[^"]+";$', f'  version = "{version}";')
    text = replace_once(
        text,
        r'(?ms)(  src = fetchFromGitHub \{\n    owner = "matt-pulsipher";\n'
        r'    repo = "GT4-revisited";\n    tag = "v\$\{version\}";\n    hash = ")[^"]+(";)',
        rf"\g<1>{source_hash}\g<2>",
    )
    text = replace_once(
        text,
        r'(?ms)(  luaSrc = fetchzip \{\n    url = ")[^"]+(";\n    hash = ")[^"]+(";)',
        rf"\g<1>{lua_url}\g<2>{lua_hash}\g<3>",
    )
    text = replace_once(
        text,
        r'(?ms)(  rcheevosSrc = stdenv\.mkDerivation \{\n'
        r'    pname = "rcheevos-source";\n    version = ")[^"]+(";\n'
        r'    src = fetchFromGitHub \{\n      owner = ")[^"]+(";\n'
        r'      repo = ")[^"]+(";\n      rev = ")[^"]+(";\n      hash = ")[^"]+(";)',
        rf"\g<1>{retro_version}\g<2>{retro_owner}\g<3>{retro_repo}\g<4>"
        rf"{retro_rev}\g<5>{retro_hash}\g<6>",
    )
    for attr, pin in git_pins.items():
        text = set_github_block(text, attr, *pin)

    package.write_text(text, encoding="utf-8")
    run(["nixfmt", str(package)])

    print(f"updated {REPOSITORY} to {target}")


if __name__ == "__main__":
    main()
