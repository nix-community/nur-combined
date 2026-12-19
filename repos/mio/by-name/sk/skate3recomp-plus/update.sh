#!/usr/bin/env nix-shell
#! nix-shell -i bash -p nix-update nixfmt-rfc-style python3
# shellcheck shell=bash

# Bumps Skate 3 Recompiled+.
#
# The SDK commit needs no editing: package.nix derives it from
# tools/apply_sdk_patches.py in the released source. Its fixed-output hash
# still has to be recomputed after a bump, because the tree it covers (the
# fork at that commit, with the release's patch applied) changes with it.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root"
dir=by-name/sk/skate3recomp-plus

case "${1-}" in
--refresh-sdk) ;;
"")
    # GitHub's release feed orders tags such as v0.2e by release date.
    version=$(python3 - <<'PY'
import re, urllib.request

url = "https://github.com/dougieprishpreed/skate3recomp-plus/releases.atom"
data = urllib.request.urlopen(url, timeout=60).read().decode()
entry = data.split("<entry>", 1)[1]
print(re.search(r'href="[^"]+/releases/tag/v?([^"]+)"', entry).group(1))
PY
    )
    nix-update --flake skate3recomp-plus --version="$version"
    ;;
*) echo "usage: update.sh [--refresh-sdk]" >&2; exit 2 ;;
esac

system=$(nix eval --raw --impure --expr builtins.currentSystem)
sdk=".#legacyPackages.$system.skate3recomp-plus.passthru.sdk"

# Refresh the SDK's unstable version from its pinned commit and release tags.
SRC=$(nix build ".#legacyPackages.$system.skate3recomp-plus.src" --no-link --print-out-paths)
rev=$(python3 - "$SRC/tools/apply_sdk_patches.py" <<'PY'
import pathlib, re, sys

match = re.search(r"^SDK_REVISION = '([0-9a-f]{40})'$", pathlib.Path(sys.argv[1]).read_text(), re.M)
if match is None:
    raise SystemExit("update.sh: SDK revision helper has no SDK_REVISION")
print(match.group(1))
PY
)

scratch=$(mktemp -d)
trap 'rm -r -- "$scratch"' EXIT
git clone --bare --filter=tree:0 --quiet https://github.com/mchughalex/rexglue-skate3.git "$scratch/sdk"
date=$(git -C "$scratch/sdk" show -s --format=%cs "$rev")
tag=$(git -C "$scratch/sdk" for-each-ref --merged "$rev" --sort=-version:refname \
    --count=1 --format='%(refname:short)' 'refs/tags/v[0-9]*')
sdk_version="${tag#v}"
sdk_version="${sdk_version:-0}-unstable-$date"

python3 - "$dir/package.nix" "$sdk_version" <<'PY'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
text = path.read_text()
match = re.search(r"sdk =\s+if sdkRevision.*?rexglue-sdk\.override \{.*?\n      \};", text, re.S)
if match is None:
    raise SystemExit("update.sh: cannot find rexglue-sdk override")
block = re.sub(r'version = "[^"]+";', f'version = "{sys.argv[2]}";', match.group())
path.write_text(text[:match.start()] + block + text[match.end():])
PY
echo "update.sh: SDK version -> $sdk_version ($rev)"
nixfmt "$dir/package.nix"

log="$scratch/sdk-build.log"

# Use a fake hash to make Nix fetch the SDK for this release even when the
# old fixed-output store path is still valid.
if nix build --impure --no-link -L --expr '
  let
    flake = builtins.getFlake (toString ./.);
    sdk = flake.legacyPackages.${builtins.currentSystem}.skate3recomp-plus.sdk;
  in
  sdk.override { outputHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="; }
' >"$log" 2>&1; then
    echo "update.sh: expected the SDK hash probe to fail with a hash mismatch" >&2
    exit 1
fi

got=$(awk '$1 == "got:" && $2 ~ /^sha256-[A-Za-z0-9+\/=]+$/ { hash = $2 } END { print hash }' "$log")
if [ -z "$got" ]; then
    echo "update.sh: the SDK build failed for a reason other than its hash:" >&2
    tail -20 "$log" >&2
    exit 1
fi

HASH=$got python3 - "$dir/package.nix" <<'PY'
import os, pathlib, re, sys

path = pathlib.Path(sys.argv[1])
text = path.read_text()
match = re.search(r"sdk =\s+if sdkRevision.*?rexglue-sdk\.override \{.*?\n      \};", text, re.S)
if match is None:
    raise SystemExit("update.sh: cannot find rexglue-sdk override")
hash_value = os.environ["HASH"]
block = re.sub(r'outputHash = "[^"]*";', f'outputHash = "{hash_value}";', match.group())
path.write_text(text[:match.start()] + block + text[match.end():])
PY
nixfmt "$dir/package.nix"
nix build "$sdk" --no-link
echo "update.sh: SDK hash -> $got"
