#!/usr/bin/env bash
#! nix-shell -i bash -p git nix python3 nixfmt-rfc-style
# shellcheck shell=bash

# Coroq releases are git tags (vX.Y.Z) on Radicle; the portable Windows
# launcher is attached to the matching GitHub-style release. Pick the newest
# tag, pin its commit/tree hash, and refresh the release zip hash.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root"
url=https://oak.radicle.garden/rad:z4UZCHMaBaq3yLXwHoG1q5DXVQL5U.git
pkg=by-name/co/coroq/package.nix

if [ $# -gt 0 ]; then
    tag=$1
else
    tag=$(git ls-remote --tags --refs "$url" 'v*' | sed 's|.*refs/tags/||' |
        grep -E '^v[0-9]+(\.[0-9]+)+$' | sort -V | tail -n 1)
fi
if [ -z "$tag" ]; then
    echo "update.sh: no release tag found at $url" >&2
    exit 1
fi
base=${tag#v}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git -C "$tmp" init -q
git -C "$tmp" fetch -q --depth=1 "$url" "refs/tags/$tag"
rev=$(git -C "$tmp" rev-parse 'FETCH_HEAD^{commit}')

tree=$(nix eval --impure --raw --expr \
    "builtins.fetchTree { type = \"git\"; url = \"$url\"; rev = \"$rev\"; }")
tree_hash=$(nix hash path "$tree")

zip_url="https://git.gtahub.st/InternalEXE/coroq/releases/download/$tag/Coroq-${base}-windows-x64.zip"
zip_file="$tmp/coroq.zip"
curl -qfsSL --retry 5 --retry-all-errors -o "$zip_file" "$zip_url"
zip_hash=$(nix hash to-sri --type sha256 "$(sha256sum "$zip_file" | cut -d' ' -f1)" 2>/dev/null)

python3 - "$pkg" "$base" "$rev" "$tree_hash" "$zip_hash" <<'PY'
import re
import sys
from pathlib import Path

package, base, rev, tree_hash, zip_hash = sys.argv[1:]
path = Path(package)
text = path.read_text(encoding="utf-8")

text, n = re.subn(r'version = "[^"]+";', f'version = "{base}";', text, count=1)
if n != 1:
    raise SystemExit(f"update.sh: no version in {package}")

text, n = re.subn(r'commit = "[0-9a-f]+";', f'commit = "{rev}";', text, count=1)
if n != 1:
    raise SystemExit(f"update.sh: no commit pin in {package}")

text, n = re.subn(
    r'(url = "https://oak\.radicle\.garden/rad:z4UZCHMaBaq3yLXwHoG1q5DXVQL5U\.git";\n(?:.*\n)*?\s+hash = ")[^"]+(";)',
    lambda match: match.group(1) + tree_hash + match.group(2),
    text,
    count=1,
)
if n != 1:
    raise SystemExit(f"update.sh: no fetchgit hash in {package}")

text, n = re.subn(
    r'(url = "https://git\.gtahub\.st/InternalEXE/coroq/releases/download/v\$\{version\}/[^"]+";\n(?:.*\n)*?\s+hash = ")[^"]+(";)',
    lambda match: match.group(1) + zip_hash + match.group(2),
    text,
    count=1,
)
if n != 1:
    raise SystemExit(f"update.sh: no release zip hash in {package}")

path.write_text(text, encoding="utf-8")
print(f"update.sh: coroq {base} ({rev[:7]})")
PY

nixfmt "$pkg"
