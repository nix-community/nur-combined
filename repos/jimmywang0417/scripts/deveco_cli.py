"""Update the DevEco CLI runtime lock without installing or executing it."""

import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import urllib.request


PACKAGE = "@deveco/deveco-cli"
MODULE = f"node_modules/{PACKAGE}"
REGISTRY = "https://registry.npmjs.org"
BIN = {"devecocli": "dist/cli.js"}


def stable_release(url: str) -> dict:
    # npm's 'latest' tag is the preview channel for this package.
    with urllib.request.urlopen(url, timeout=30) as response:
        return json.load(response)


def version_key(version: str) -> tuple:
    match = re.fullmatch(r"([0-9]+\.[0-9]+\.[0-9]+)(-stable)?", version)
    if not match:
        raise SystemExit("deveco-cli: unexpected stable version")
    return (*map(int, match[1].split(".")), match[2] is None)


def validate_source(name: str, version: str, url: str, digest: str) -> None:
    expected = f"{REGISTRY}/{name}/-/{name.split('/')[-1]}-{version}.tgz"
    if (not re.fullmatch(r"(?:@[a-z0-9._-]+/)?[a-z0-9][a-z0-9._-]*", name)
            or not re.fullmatch(r"[0-9][0-9a-zA-Z.+-]*", version)
            or url != expected or not re.fullmatch(r"sha512-[A-Za-z0-9+/]{86}==", digest)):
        raise SystemExit(f"deveco-cli: expected a pinned npm registry tarball for {name}")


def validate_lock(lock: dict, release: dict) -> None:
    packages = lock["packages"]
    cli = packages[MODULE]
    if (lock["lockfileVersion"] != 3
            or packages[""]["dependencies"] != {PACKAGE: release["version"]}
            or cli["version"] != release["version"] or cli["bin"] != BIN
            or cli["integrity"] != release["dist"]["integrity"]
            or cli["resolved"] != release["dist"]["tarball"]):
        raise SystemExit("deveco-cli: lock does not match the stable release")
    for path, entry in packages.items():
        if path:
            name = path.rsplit("node_modules/", 1)[-1]
            validate_source(name, entry["version"], entry["resolved"], entry["integrity"])
            if entry.get("hasInstallScript") and path != MODULE:
                raise SystemExit(f"deveco-cli: review new lifecycle script in {name}")


def update_deveco_cli(item: dict, root: Path, *, check: bool = False) -> bool:
    path = root / item["file"]
    lock = json.loads(path.read_text())
    current = lock["packages"][MODULE]["version"]
    release = stable_release(item["versionUrl"])
    version = release["version"]
    dist = release["dist"]
    if release["name"] != PACKAGE or release["bin"] != BIN or release["license"] != "MIT":
        raise SystemExit("deveco-cli: review package identity, entry point or license")
    if version_key(version) < version_key(current):
        raise SystemExit("deveco-cli: refusing a downgrade")
    validate_source(PACKAGE, version, dist["tarball"], dist["integrity"])
    print(f"deveco-cli: {current} -> {version}")
    if current == version:
        validate_lock(lock, release)
        return False
    if check:
        return False

    # Preserve matching transitive pins. Resolve in an isolated home without
    # credentials or lifecycle scripts. Nix verifies every tarball before use.
    with tempfile.TemporaryDirectory(dir=path.parent) as tmp:
        directory = Path(tmp)
        manifest = {"name": lock["name"], "private": True, "dependencies": {PACKAGE: version}}
        (directory / "package.json").write_text(json.dumps(manifest))
        candidate = directory / "package-lock.json"
        candidate.write_bytes(path.read_bytes())
        subprocess.run(
            ["npm", "install", "--package-lock-only", "--ignore-scripts", "--no-audit",
             "--no-fund", "--no-update-notifier", "--lockfile-version=3", f"--registry={REGISTRY}"],
            cwd=directory, env={"HOME": tmp, "PATH": os.environ["PATH"]}, check=True, timeout=600,
        )
        validate_lock(json.loads(candidate.read_text()), release)
        candidate.replace(path)
    return True
