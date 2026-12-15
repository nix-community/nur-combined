#!/usr/bin/env nix-shell
#!nix-shell -i bash -p bash nix nix-update python3
# shellcheck shell=bash
#
# Updates raven's src and cargoDeps, then regenerates pins.json from the new
# source: the library releases the installer components are built from
# (UPSTREAM in scripts/provision-installer.py), the SQLite amalgamation
# (scripts/provision-sqlite.py) and the code signing roots
# (native/nt/code_signing_roots.inc).
#
# Run from the NixOS/ directory (scripts/nix-update.sh does this): nix-update
# evaluates the package set in NixOS/default.nix, and the script itself is
# copied into the Nix store, so package.nix can't be found relative to "$0".

set -euo pipefail

dir="pkgs/by-name/raven"
if ! [ -e "$dir/package.nix" ]; then
  echo "Unable to find $dir/package.nix; run this from the NixOS/ directory" >&2
  exit 1
fi

# Upstream moves a `nightly` tag along main, which would otherwise become the version prefix
nix-update raven --version=branch --version-regex='(0-unstable-.*)'

src="$(nix-build --no-out-link -A raven.src)"

python3 -I - "$src" "$dir/pins.json" <<'EOF'
import ast
import base64
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

src, pins_path = Path(sys.argv[1]), Path(sys.argv[2])
old = json.loads(pins_path.read_text()) if pins_path.exists() else {}


def sri(hex_digest):
    return "sha256-" + base64.b64encode(bytes.fromhex(hex_digest)).decode()


def assignments(path):
    """The module-level `NAME = <expr>` nodes of a script, read without running it."""
    tree = ast.parse(path.read_text())
    return {
        target.id: node.value
        for node in tree.body
        if isinstance(node, ast.Assign)
        for target in node.targets
        if isinstance(target, ast.Name)
    }


# UPSTREAM = {"zlib": dict(version=..., sha256=..., urls=(...), ...), ...}
upstream = assignments(src / "scripts/provision-installer.py")["UPSTREAM"]
installer = []
for key, call in zip(upstream.keys, upstream.values):
    name = ast.literal_eval(key)
    release = {kw.arg: ast.literal_eval(kw.value) for kw in call.keywords}
    urls = [url.format(version=release["version"]) for url in release["urls"]]
    # The name provision-installer.py looks for in its output directory, from its first address
    name = f"{name}-{release['version']}-source.tar.{urls[0].rsplit('.', 1)[1]}"
    # fetchurl takes the first address that answers, unchecked, and zlib.net answers GitHub's runners with a page in place of the
    # archive, so GitHub's copies go first
    urls.sort(key=lambda url: not url.startswith("https://github.com/"))
    installer.append({"name": name, "urls": urls, "hash": sri(release["sha256"])})

# sqlite.org publishes SHA3-256 hashes only, so the archive is downloaded to learn its SHA-256
sqlite_vars = assignments(src / "scripts/provision-sqlite.py")
version = ast.literal_eval(sqlite_vars["VERSION"])
sha3 = ast.literal_eval(sqlite_vars["SHA3_256"])
url = "".join(
    part.value if isinstance(part, ast.Constant) else {"VERSION": version}[part.value.id]
    for part in sqlite_vars["URL"].values
)
sqlite = old.get("sqlite")
if not sqlite or sqlite["url"] != url:
    prefetch = json.loads(subprocess.check_output(["nix", "store", "prefetch-file", "--json", url]))
    actual = hashlib.sha3_256(Path(prefetch["storePath"]).read_bytes()).hexdigest()
    if actual != sha3:
        sys.exit(f"{url}: SHA3-256 {actual} is not the pinned {sha3}")
    sqlite = {"url": url, "hash": prefetch["hash"]}

# The pattern provision-roots.py reads the table with
table = (src / "native/nt/code_signing_roots.inc").read_text()
roots = {
    name: {"url": url, "hash": sri(digest)}
    for name, url, digest in re.findall(r'^\{"([^"]+)", "([^"]+)", "([0-9a-f]{64})"\},$', table, re.M)
}
if not roots:
    sys.exit("no code signing roots found in native/nt/code_signing_roots.inc")

pins = {"installer": installer, "sqlite": sqlite, "roots": roots}
pins_path.write_text(json.dumps(pins, indent=2) + "\n")
EOF
