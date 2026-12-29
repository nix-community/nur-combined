#!/usr/bin/env nix-shell
#! nix-shell -i bash -p curl nix nixfmt python3
# shellcheck shell=bash

# Bumps inhale-launcher and refreshes the shaderc static library pinned by
# upstream's tools.lock. The builder compiles its game's Rust against this exact
# shaderc archive, so its version, URL and hash move with the source.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root"
dir=by-name/in/inhale-launcher
repo=https://github.com/mario-ttide/Inhale.git

if [ $# -ge 1 ]; then
    tag="v${1#v}"
else
    tag=$(
        git ls-remote --tags --refs "$repo" |
            sed 's|.*refs/tags/||' |
            grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' |
            sort -V |
            tail -n 1
    )
    if [ -z "$tag" ]; then
        echo "update.sh: no vX.Y.Z release tag found" >&2
        exit 1
    fi
fi
version=${tag#v}
echo "update.sh: $tag ($version)"

source_hash=$(nix-prefetch-url --unpack "https://github.com/mario-ttide/Inhale/archive/refs/tags/$tag.tar.gz")
source_hash=$(nix hash convert --hash-algo sha256 --to sri "$source_hash")

lock=$(curl -fsSL --retry 3 "https://raw.githubusercontent.com/mario-ttide/Inhale/$tag/tools.lock")

VERSION="$version" SOURCE_HASH="$source_hash" TOOLS_LOCK="$lock" python3 - "$dir/package.nix" <<'PY'
import base64
import os
import pathlib
import re
import sys


def sri(hex_digest):
    return "sha256-" + base64.b64encode(bytes.fromhex(hex_digest)).decode()


def tool(lock, name):
    for line in lock.splitlines():
        fields = line.split()
        if fields[:2] == ["tool", name] and "linux-x64" in fields:
            return fields
    raise SystemExit(f"update.sh: tools.lock has no linux-x64 {name} tool")


def replace_in_block(text, marker, updates, end_marker):
    start = text.index(marker)
    end = text.index(end_marker, start)
    block = text[start:end]
    for pattern, replacement in updates:
        block, count = re.subn(pattern, replacement, block, count=1, flags=re.M)
        if count != 1:
            raise SystemExit(f"update.sh: cannot update {pattern!r} in {marker!r}")
    return text[:start] + block + text[end:]


shaderc = tool(os.environ["TOOLS_LOCK"], "shaderc")
shaderc_version = shaderc[2]
shaderc_hash = sri(shaderc[4])
shaderc_url = next(field for field in shaderc[8:] if field.startswith("http"))

path = pathlib.Path(sys.argv[1])
text = path.read_text()
new_text, count = re.subn(
    r'^  version = ".*";$',
    f'  version = "{os.environ["VERSION"]}";',
    text,
    count=1,
    flags=re.M,
)
if count != 1:
    raise SystemExit("update.sh: cannot find package version")

new_text = replace_in_block(
    new_text,
    "  src = fetchFromGitHub {",
    [(r'^    hash = ".*";$', f'    hash = "{os.environ["SOURCE_HASH"]}";')],
    "  };",
)
new_text = replace_in_block(
    new_text,
    "  shadercStatic = stdenvNoCC.mkDerivation {",
    [
        (r'^    version = ".*";$', f'    version = "{shaderc_version}";'),
        (r'^      url = ".*";$', f'      url = "{shaderc_url}";'),
        (r'^      hash = ".*";$', f'      hash = "{shaderc_hash}";'),
    ],
    "  };",
)
path.write_text(new_text)
print(f"update.sh: source -> {os.environ['VERSION']}")
print(f"update.sh: shaderc -> {shaderc_version} ({shaderc_hash})")
PY

nixfmt "$dir/package.nix"
