#!/usr/bin/env bash
#! nix-shell -i bash -p git nix python3 nixfmt-rfc-style
# shellcheck shell=bash

# Vodka Continued's releases are `vodka-continued-X.Y.Z` tags on CodeFloe. The
# source hash is whatever Nix's own fetchgit gives for the tag's commit: the
# script asks it by building the source with a fake hash and reading the
# mismatch.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root"
url=https://codefloe.com/ClemEsBot1/vodka-continued
pkg=by-name/vo/vodka-continued/package.nix

if [ $# -gt 0 ]; then
    version=${1#vodka-continued-}
else
    version=$(git ls-remote --tags --refs "$url" 'vodka-continued-*' |
        sed 's|.*refs/tags/vodka-continued-||' | grep -E '^[0-9]+(\.[0-9]+)+$' | sort -V | tail -n 1)
fi
if [ -z "$version" ]; then
    echo "update.sh: no release tag found at $url" >&2
    exit 1
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git -C "$tmp" init -q
git -C "$tmp" fetch -q --depth=1 "$url" "refs/tags/vodka-continued-$version"
rev=$(git -C "$tmp" rev-parse 'FETCH_HEAD^{commit}')
stamp=$(date -u -d "@$(git -C "$tmp" show -s --format=%ct "$rev")" +%Y%m%d%H%M%S)

python3 - "$pkg" "$version" "$rev" "$stamp" <<'PY'
import re
import sys
from pathlib import Path

package, version, rev, stamp = sys.argv[1:]
path = Path(package)
text = path.read_text(encoding="utf-8")

def sub(pattern, repl, why):
    global text
    text, n = re.subn(pattern, repl, text, count=1)
    if n != 1:
        raise SystemExit(f"update.sh: no {why} in {package}")

sub(r'version = "[^"]+";', f'version = "{version}";', "version")
sub(r'rev = "[0-9a-f]+";', f'rev = "{rev}";', "rev")
sub(r'buildStamp = "[0-9]+";', f'buildStamp = "{stamp}";', "buildStamp")
sub(
    r'(url = "https://codefloe\.com/ClemEsBot1/vodka-continued\.git";\n(?:.*\n)*?\s+hash = ")[^"]+(";)',
    lambda m: m.group(1) + "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=" + m.group(2),
    "source hash",
)
path.write_text(text, encoding="utf-8")
PY

out=$(nix build --impure --no-link --print-out-paths --expr "
  let
    f = builtins.getFlake \"$root\";
    pkgs = f.inputs.nixpkgs.legacyPackages.\${builtins.currentSystem};
  in
  (pkgs.callPackage $root/$pkg { }).src
" 2>&1 || true)
hash=$(printf '%s\n' "$out" | sed -n 's/^ *got: *\(sha256-[A-Za-z0-9+/=]*\)$/\1/p' | head -n 1)
if [ -z "$hash" ]; then
    printf '%s\n' "$out" >&2
    echo "update.sh: could not read the source hash" >&2
    exit 1
fi

python3 - "$pkg" "$hash" <<'PY'
import re
import sys
from pathlib import Path

package, hash_ = sys.argv[1:]
path = Path(package)
text = path.read_text(encoding="utf-8")
text, n = re.subn(
    r'(url = "https://codefloe\.com/ClemEsBot1/vodka-continued\.git";\n(?:.*\n)*?\s+hash = ")[^"]+(";)',
    lambda m: m.group(1) + hash_ + m.group(2),
    text,
    count=1,
)
if n != 1:
    raise SystemExit(f"update.sh: no source hash in {package}")
path.write_text(text, encoding="utf-8")
PY

nixfmt "$pkg"
echo "update.sh: vodka-continued $version ($rev)"
