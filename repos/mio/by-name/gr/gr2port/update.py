#!/usr/bin/env python3
"""Update gr2port to the newest release tag.

The source carries submodules and this package patches files inside two of
them, so the script also checks that every local patch still applies to the
new tag. FFmpeg is built from source through `shared/ps-ffmpeg.nix`, so the
upstream ffmpeg-core prebuilt archive no longer pins anything here.
"""

from __future__ import annotations

import json
import re
import subprocess
import tarfile
import tempfile
import urllib.request
from pathlib import Path


OWNER = "junminlee2004"
REPO = "GR2port"
REPO_URL = f"https://github.com/{OWNER}/{REPO}"
PACKAGE = Path("by-name/gr/gr2port/package.nix")
PATCH_DIR = Path("by-name/gr/gr2port")
TAG_RE = re.compile(r"v(\d+(?:\.\d+)+)")


def run(*args: str) -> str:
    return subprocess.check_output(args, text=True).strip()


def latest_tag() -> tuple[str, str]:
    """The newest release tag and its commit."""
    found = []
    tags: dict[str, str] = {}
    for line in run("git", "ls-remote", "--tags", "--refs", REPO_URL).splitlines():
        rev, ref = line.split("\t", 1)
        tag = ref.removeprefix("refs/tags/")
        if TAG_RE.fullmatch(tag):
            found.append((tuple(map(int, TAG_RE.fullmatch(tag).group(1).split("."))), tag))
            tags[tag] = rev
    if not found:
        raise SystemExit("error: no release tag found")
    tag = max(found)[1]
    return tag, tags[tag]


def prefetch_source(revision: str) -> str:
    data = json.loads(
        run(
            "nix-prefetch-git",
            "--url",
            REPO_URL,
            "--rev",
            revision,
            "--fetch-submodules",
            "--quiet",
        )
    )
    return data["hash"]


def submodules(tag: str, paths: set[str]) -> dict[str, tuple[str, str]]:
    """Map each requested submodule path to its URL and revision at `tag`."""
    config = urllib.request.urlopen(
        f"https://raw.githubusercontent.com/{OWNER}/{REPO}/{tag}/.gitmodules", timeout=60
    ).read().decode()
    urls = {}
    for section in re.split(r'(?m)^\[submodule "[^"]+"\]\n', config)[1:]:
        path = re.search(r"(?m)^\s*path = (\S+)$", section)
        url = re.search(r"(?m)^\s*url = (\S+)$", section)
        if path and url:
            urls[path.group(1)] = url.group(1)
    with tempfile.TemporaryDirectory(prefix="gr2port-tree-") as tmp:
        run("git", "-C", tmp, "init", "-q")
        run("git", "-C", tmp, "fetch", "-q", "--depth=1", "--filter=blob:none", REPO_URL, f"refs/tags/{tag}")
        entries = run("git", "-C", tmp, "ls-tree", "FETCH_HEAD", "--", *sorted(paths))

    revisions = {}
    for line in entries.splitlines():
        metadata, path = line.split("\t", 1)
        _, kind, revision = metadata.split()
        if kind == "commit":
            revisions[path] = revision
    if missing := paths - revisions.keys():
        raise SystemExit(f"error: missing submodules in {tag}: {', '.join(sorted(missing))}")
    return {path: (urls[path], revisions[path]) for path in sorted(paths)}


def patch_target(patch: Path) -> str:
    match = re.search(r"(?m)^\+\+\+ b/(\S+)", patch.read_text())
    if match is None:
        raise SystemExit(f"error: {patch.name} has no target file")
    return match.group(1)


def check_patches(tag: str) -> None:
    patches = sorted(PATCH_DIR.glob("*.patch"))
    with tempfile.TemporaryDirectory() as tmp:
        archive = Path(tmp) / "src.tar.gz"
        urllib.request.urlretrieve(f"{REPO_URL}/archive/refs/tags/{tag}.tar.gz", archive)
        with tarfile.open(archive) as tar:
            tar.extractall(tmp, filter="data")
        src_dir = next(p for p in Path(tmp).iterdir() if p.is_dir())

        # Submodule sources are not in the archive; fetch the pinned revision
        # of each submodule a patch touches.
        missing = set()
        for patch in patches:
            target = patch_target(patch)
            if not (src_dir / target).exists():
                missing.add("/".join(target.split("/")[:2]))
        for index, (path, (url, revision)) in enumerate(submodules(tag, missing).items()):
            repo_url = re.sub(r"\.git$", "", url)
            sub_archive = Path(tmp) / f"sub{index}.tar.gz"
            urllib.request.urlretrieve(f"{repo_url}/archive/{revision}.tar.gz", sub_archive)
            unpacked = Path(tmp) / f"sub{index}"
            with tarfile.open(sub_archive) as tar:
                tar.extractall(unpacked, filter="data")
            tree = next(p for p in unpacked.iterdir() if p.is_dir())
            submodule = src_dir / path
            submodule.parent.mkdir(parents=True, exist_ok=True)
            tree.rename(submodule)

        failures = []
        for patch in patches:
            result = subprocess.run(
                ["patch", "-p1", "--dry-run", "-i", str(patch.resolve())],
                cwd=src_dir,
                capture_output=True,
                text=True,
            )
            if result.returncode != 0:
                failures.append((patch.name, result.stdout + result.stderr))
        for name, output in failures:
            print(f"error: {name} no longer applies:\n{output}")
        if failures:
            raise SystemExit("error: rebase the failing patches before building")


def main() -> None:
    root = Path(run("git", "rev-parse", "--show-toplevel"))
    package_path = root / PACKAGE
    text = package_path.read_text()

    tag, revision = latest_tag()
    version = tag.removeprefix("v")
    old = re.search(r'(?m)^  version = "([^"]+)";', text)
    if old is None:
        raise SystemExit("error: could not determine the gr2port version")
    old_version = old.group(1)

    if old_version != version:
        text = re.sub(
            r'(?m)^  version = "[^"]+";', f'  version = "{version}";', text, count=1
        )
        match = re.search(r"  src = fetchFromGitHub \{.*?\n  \};", text, re.DOTALL)
        if match is None:
            raise SystemExit("error: could not find the source")
        block, count = re.subn(
            r'(?m)^(\s*hash = ")[^"]*(";)',
            rf"\g<1>{prefetch_source(revision)}\g<2>",
            match.group(0),
        )
        if count != 1:
            raise SystemExit("error: could not update the source hash")
        text = text[: match.start()] + block + text[match.end() :]
        package_path.write_text(text)

    print(f"gr2port: {old_version} -> {version} ({tag})")

    check_patches(tag)
    print("patches: all local patches apply")


if __name__ == "__main__":
    main()
