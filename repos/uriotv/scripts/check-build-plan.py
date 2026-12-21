#!/usr/bin/env python3
"""Fail fast when a package build would compile a toolchain from source.

Reads `nix build --dry-run` stderr on stdin. A local compiler/SDK bootstrap
(e.g. a source-built .NET SDK -> dotnet-vmr) can take hours and hit the CI job
timeout; report it in seconds. Cheap wrappers around cached tools are allowed.

Exit 0: plan acceptable. Exit 3: heavy derivations listed on stdout.
"""
import re
import subprocess
import sys

HEAVY = re.compile(
    r"^[a-z0-9]{32}-(?:dotnet-vmr|rustc|ghc|llvm|clang|gcc|openjdk|nodejs(?:-slim)?|"
    r"webkitgtk|qtwebengine|chromium|electron-unwrapped)-[0-9][^/]*\.drv$"
)
NODEJS = re.compile(r"^[a-z0-9]{32}-nodejs-([0-9][^/]*)\.drv$")


def planned_builds(text):
    builds, in_section = [], False
    for line in text.splitlines():
        if re.match(r"^(?:this derivation|these \d+ derivations) will be built:", line.strip()):
            in_section = True
            continue
        if in_section and line.startswith("  /nix/store/"):
            builds.append(line.strip())
            continue
        in_section = False
    return builds


def is_heavy(path):
    name = path.removeprefix("/nix/store/")
    if not HEAVY.fullmatch(name):
        return False
    node = NODEJS.fullmatch(name)
    if node is None:
        return True

    # Newer nixpkgs uses nodejs for a symlinkJoin of nodejs-slim and its
    # npm/corepack outputs. Older nixpkgs compiles Node as nodejs itself.
    # Exempt the join only when we can identify its same-version Node input;
    # if that input needs compilation, its own -slim derivation is flagged.
    try:
        refs = subprocess.check_output(["nix-store", "--query", "--references", path], text=True)
    except (OSError, subprocess.CalledProcessError):
        return True
    slim = re.compile(rf"/nix/store/[a-z0-9]{{32}}-nodejs-slim-{re.escape(node[1])}\.drv")
    return not any(slim.fullmatch(ref) for ref in refs.splitlines())


def main():
    heavy = [p for p in planned_builds(sys.stdin.read()) if is_heavy(p)]
    if heavy:
        print("\n".join(heavy))
        return 3
    return 0


if __name__ == "__main__":
    sys.exit(main())
