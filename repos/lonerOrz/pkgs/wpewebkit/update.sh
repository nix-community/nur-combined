#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
index_url="https://wpewebkit.org/releases/"
sri_script="$script_dir/../../.github/script/fetch-sri-hash.sh"

version="$(
  curl -fsSL "$index_url" \
    | grep -oE 'wpewebkit-[0-9]+\.[0-9]+\.[0-9]+\.tar\.xz' \
    | sed -E 's/^wpewebkit-(.*)\.tar\.xz$/\1/' \
    | sort -Vu \
    | tail -n 1
)"

if [ -z "$version" ]; then
  echo "wpewebkit: no release version found at $index_url" >&2
  exit 1
fi

current="${UPDATE_NIX_OLD_VERSION:-}"
if [ -z "$current" ]; then
  current="$(sed -n 's/^  version = "\(.*\)";$/\1/p' default.nix)"
fi

if [ "$version" = "$current" ] && [ "${FORCE_UPDATE:-}" != "true" ]; then
  echo "wpewebkit: up to date ($version)"
  exit 0
fi

url="${index_url}wpewebkit-${version}.tar.xz"
hash="$("$sri_script" "$url")"

sed -i -E "s|^  version = \".*\";$|  version = \"$version\";|" default.nix
sed -i -E "s|^    hash = \"[^\"]*\";$|    hash = \"$hash\";|" default.nix

echo "wpewebkit: $current -> $version ($hash)"
