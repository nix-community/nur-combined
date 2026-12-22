#!/usr/bin/env python3
import argparse
import os
from pathlib import Path
import re
import subprocess
import sys


def parse_version(v: str):
    return [int(x) for x in v.split(".") if x.isdigit()]


def get_latest_tag() -> str:
    print("Fetching latest tags from clice-io/clice...")
    env = dict(os.environ, GIT_TERMINAL_PROMPT="0")
    tags_out = subprocess.check_output(
        ["git", "ls-remote", "--tags", "https://github.com/clice-io/clice.git"],
        text=True,
        env=env,
    )
    versions = []
    for line in tags_out.splitlines():
        parts = line.split()
        if len(parts) >= 2 and parts[1].startswith("refs/tags/"):
            tag = parts[1][len("refs/tags/") :]
            if not tag.endswith("^{}") and re.match(r"^v[0-9]+(\.[0-9]+)+$", tag):
                versions.append(tag[1:])
    if not versions:
        raise RuntimeError("No valid release tags found in clice-io/clice")
    versions.sort(key=parse_version)
    return versions[-1]


def get_registry_rev() -> str:
    print("Fetching latest gh-pages commit from clice-io/bazel...")
    env = dict(os.environ, GIT_TERMINAL_PROMPT="0")
    out = subprocess.check_output(
        [
            "git",
            "ls-remote",
            "https://github.com/clice-io/bazel.git",
            "refs/heads/gh-pages",
        ],
        text=True,
        env=env,
    )
    for line in out.splitlines():
        parts = line.split()
        if parts and re.match(r"^[0-9a-f]{40}$", parts[0]):
            return parts[0]
    raise RuntimeError("Could not resolve gh-pages commit from clice-io/bazel")


def prefetch_src_hash(version: str) -> str:
    url = f"https://github.com/clice-io/clice/archive/refs/tags/v{version}.tar.gz"
    print(f"Prefetching {url}...")
    raw_hash = subprocess.check_output(
        ["nix-prefetch-url", "--unpack", url],
        text=True,
    ).strip()
    sri_hash = subprocess.check_output(
        ["nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", raw_hash],
        text=True,
    ).strip()
    return sri_hash


def get_current_system() -> str:
    return subprocess.check_output(
        ["nix", "eval", "--impure", "--raw", "--expr", "builtins.currentSystem"],
        text=True,
    ).strip()


def compute_deps_hash(repo_root: Path, system: str) -> str:
    print("Vendoring clice dependencies for", system, flush=True)
    proc = subprocess.run(
        ["nix", "build", "--no-link", f".#legacyPackages.{system}.clice.deps"],
        cwd=repo_root,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    match = re.search(r"got:\s+(sha256-[A-Za-z0-9+/=]+)", proc.stdout)
    if not match:
        print(proc.stdout, file=sys.stderr)
        raise RuntimeError("Failed to determine the clice vendor hash")
    return match.group(1)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("target", nargs="?")
    parser.add_argument("--version")
    args = parser.parse_args()
    target = (args.version or args.target or get_latest_tag()).removeprefix("v")
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+)+", target):
        raise RuntimeError(f"Invalid release version: {target}")

    root = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip())
    package = root / "by-name/cl/clice/package.nix"
    original = package.read_text(encoding="utf-8")
    system = get_current_system()
    match = re.search(
        rf"(?ms)^      {re.escape(system)} = \{{\n(.*?)^      \}};", original
    )
    if not match:
        raise RuntimeError(f"No release pins for {system}")
    release = match.group(1)

    def set_pin(name: str, value: str) -> None:
        nonlocal release
        release, count = re.subn(
            rf'(?m)^(        {name} = )"[^"]+";',
            rf'\g<1>"{value}";',
            release,
            count=1,
        )
        if count != 1:
            raise RuntimeError(f"No {name} pin for {system}")

    def write_release() -> None:
        package.write_text(original[:match.start(1)] + release + original[match.end(1):], encoding="utf-8")

    if f'version = "{target}";' in release:
        print(f"clice is already at {target} on {system}")
        return 0

    set_pin("version", target)
    set_pin("sourceHash", prefetch_src_hash(target))
    if "registryRev =" in release:
        set_pin("registryRev", get_registry_rev())
    set_pin("depsHash", "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=")

    try:
        write_release()
        set_pin("depsHash", compute_deps_hash(root, system))
        write_release()
    except BaseException:
        package.write_text(original, encoding="utf-8")
        raise

    print(f"Updated clice to {target} on {system}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as e:  # The update script should fail with a message, not a traceback.
        print(f"error: {e}", file=sys.stderr)
        sys.exit(1)
