#!/usr/bin/env bash
#! nix-shell -i bash -p git nix python3 nixfmt-rfc-style
# shellcheck shell=bash

# Suspect's source is the `vX.Y.Z` tags of its GitHub repository. The source
# hash is whatever Nix's own fetchgit gives for the tag's commit: the script
# asks it by building the source with a fake hash and reading the mismatch.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root"
url=https://github.com/DKSus17/Suspect.git
pkg=by-name/su/suspect/package.nix

if [ $# -gt 0 ]; then
    version=${1#v}
else
    version=$(git ls-remote --tags --refs "$url" 'v*' |
        sed 's|.*refs/tags/v||' | grep -E '^[0-9]+(\.[0-9]+)+$' | sort -V | tail -n 1)
fi
if [ -z "$version" ]; then
    echo "update.sh: no release tag found at $url" >&2
    exit 1
fi

rev=$(git ls-remote --tags --refs "$url" "refs/tags/v$version" | cut -f1)
if [ -z "$rev" ]; then
    echo "update.sh: no tag v$version at $url" >&2
    exit 1
fi

python3 - "$pkg" "$version" "$rev" <<'PY'
import re
import sys
from pathlib import Path

package, version, rev = sys.argv[1:]
path = Path(package)
text = path.read_text(encoding="utf-8")

text, n = re.subn(r'version = "[^"]+";', f'version = "{version}";', text, count=1)
if n != 1:
    raise SystemExit(f"update.sh: no version in {package}")

text, n = re.subn(r'rev = "[0-9a-f]+";', f'rev = "{rev}";', text, count=1)
if n != 1:
    raise SystemExit(f"update.sh: no rev in {package}")

text, n = re.subn(
    r'(url = "https://github\.com/DKSus17/Suspect\.git";\n(?:.*\n)*?\s+hash = ")[^"]+(";)',
    lambda m: m.group(1) + "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=" + m.group(2),
    text,
    count=1,
)
if n != 1:
    raise SystemExit(f"update.sh: no source hash in {package}")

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
    r'(url = "https://github\.com/DKSus17/Suspect\.git";\n(?:.*\n)*?\s+hash = ")[^"]+(";)',
    lambda m: m.group(1) + hash_ + m.group(2),
    text,
    count=1,
)
if n != 1:
    raise SystemExit(f"update.sh: no source hash in {package}")
path.write_text(text, encoding="utf-8")
PY

nixfmt "$pkg"
echo "update.sh: suspect $version ($rev)"
