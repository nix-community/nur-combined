#!/usr/bin/env nix-shell
#! nix-shell -i bash -p nix-update nixfmt python3
# shellcheck shell=bash

# Bumps Skate 3 Recomp.
#
# The source tag determines the SDK submodule pin and its date; refresh
# those with the release, then recompute the SDK fixed-output hash.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root"
dir=by-name/sk/skate3recomp

version=$(python3 - <<'PY'
import re, urllib.request

url = "https://github.com/mchughalex/skate3recomp/releases.atom"
data = urllib.request.urlopen(url, timeout=60).read().decode()
entry = data.split("<entry>", 1)[1]
print(re.search(r"<title>\s*v?([^<]+?)\s*</title>", entry).group(1))
PY
)

nix-update skate3recomp --version="$version"

nixfmt "$dir/package.nix"

system=$(nix eval --raw --impure --expr builtins.currentSystem)
sdk=".#legacyPackages.$system.skate3recomp.passthru.sdk"

# The SDK commit is the release's third_party/rexglue-sdk gitlink. Its date
# comes from that commit, matching the repository's 0-unstable-<date> form.
TAG="v$version" PACKAGE_NIX="$dir/package.nix" python3 - <<'PY'
import json, os, pathlib, re, urllib.request

tag = os.environ["TAG"]
headers = {"User-Agent": "nurpkgs-update"}


def get(url):
    request = urllib.request.Request(url, headers=headers)
    return json.load(urllib.request.urlopen(request, timeout=60))


sdk_path = "third_party/rexglue-sdk"
contents = get(
    f"https://api.github.com/repos/mchughalex/skate3recomp/contents/{sdk_path}?ref={tag}"
)
rev = contents["sha"]
commit = get(f"https://api.github.com/repos/mchughalex/rexglue-skate3/commits/{rev}")
date = commit["commit"]["committer"]["date"][:10]

path = pathlib.Path(os.environ["PACKAGE_NIX"])
text = path.read_text()
match = re.search(r"sdk = rexglue-sdk\.override \{.*?\n  \};", text, re.S)
if match is None:
    raise SystemExit("update.sh: cannot find rexglue-sdk override")
block = match.group()
block = re.sub(r'rev = "[0-9a-f]+";', f'rev = "{rev}";', block)
block = re.sub(r'version = "0-unstable-[0-9-]+";', f'version = "0-unstable-{date}";', block)
path.write_text(text[:match.start()] + block + text[match.end():])
print(f"update.sh: SDK -> {rev} ({date})")
PY
nixfmt "$dir/package.nix"

log=$(mktemp)
trap 'rm -f "$log"' EXIT

if nix build "$sdk" --no-link -L >"$log" 2>&1; then
    echo "update.sh: the SDK pin still matches"
    exit 0
fi

got=$(grep -oE 'got: +sha256-[A-Za-z0-9+/=]+' "$log" | tail -1 | awk '{print $2}')
if [ -z "$got" ]; then
    echo "update.sh: the SDK build failed for a reason other than its hash:" >&2
    tail -20 "$log" >&2
    exit 1
fi

HASH=$got python3 - "$dir/package.nix" <<'PY'
import os, pathlib, re, sys

path = pathlib.Path(sys.argv[1])
text = path.read_text()
match = re.search(r"sdk = rexglue-sdk\.override \{.*?\n  \};", text, re.S)
if match is None:
    raise SystemExit("update.sh: cannot find rexglue-sdk override")
hash_value = os.environ["HASH"]
block = re.sub(r'outputHash = "[^"]*";', f'outputHash = "{hash_value}";', match.group())
path.write_text(text[:match.start()] + block + text[match.end():])
PY
nixfmt "$dir/package.nix"
echo "update.sh: SDK hash -> $got"
