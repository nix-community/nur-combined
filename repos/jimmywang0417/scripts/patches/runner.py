"""Validate from the index and publish at most one reviewed patch to the work tree."""

import argparse
import os
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

from .engine import previous, repair
from .inputs import CC, IDE, ROOT, RULES, nix_build, patch_path, run, source
from .syntax import require


def snapshot(path):
    path.mkdir()
    run("git", "checkout-index", "--all", "--prefix=" + str(path) + "/")


def candidate(pkg, root, diff):
    (root / patch_path(pkg)).write_text(diff)
    if pkg == IDE:
        # No archive acquisition. Validate the public packaging input in Nix.
        nix_build(root, "--impure", "--file", "scripts/patches/ide-check.nix")
        return
    nix_build(root, ".#" + pkg)
    if pkg == CC:
        nix_build(root, "--impure", "--file", "scripts/patches/cc-tests.nix")


def migrate(pkg, base, target, *, publish=False, build=True, history=None):
    path = patch_path(pkg)
    patch = (base/path).read_text()
    original = source(pkg, base)
    upstream = source(pkg, target) if base != target else original

    def check(diff, _files):
        if not build:
            return
        with TemporaryDirectory() as tmp:
            tree = Path(tmp) / "project"
            shutil.copytree(target, tree, symlinks=True, ignore=shutil.ignore_patterns(".git"))
            candidate(pkg, tree, diff)

    require(not publish or build, "cannot publish a dry run")
    label, diff = repair(pkg, original, upstream, patch, check,
                         previous(pkg) if history is None else history)
    stage = "built and validated" if build else "source checks only"
    print(f"{pkg} {stage} via {label}", flush=True)
    if publish and (output := os.environ.get("GITHUB_STEP_SUMMARY")):
        with open(output, "a", encoding="utf-8") as report:
            print(f"- {pkg} passed isolated checks via {label}", file=report)
    if publish:
        require(pkg != IDE, "licensed IDE build required")
        require((ROOT/path).read_text() == patch, "patch changed concurrently")
        if patch != diff:
            (ROOT/path).write_text(diff)
    return label, diff


def update(pkg):
    with TemporaryDirectory() as tmp:
        base, target = Path(tmp)/"old", Path(tmp)/"target"
        snapshot(base)
        snapshot(target)
        # Only take the new recipe and lock file from the uncommitted update.
        for name in ("default.nix", "Cargo.lock", "linux.nix"):
            path = Path("pkgs", pkg, name)
            if (ROOT/path).exists():
                shutil.copyfile(ROOT/path, target/path)
        migrate(pkg, base, target, publish=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("package", choices=RULES)
    args = parser.parse_args()
    try:
        update(args.package)
    except Exception as exc:
        if output := os.environ.get("GITHUB_STEP_SUMMARY"):
            message = str(exc).splitlines()[0][:240] if str(exc) else type(exc).__name__
            with open(output, "a", encoding="utf-8") as report:
                print(f"- {args.package} kept unchanged — {message}", file=report)
        raise
