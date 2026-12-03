#!/usr/bin/env bash
# Bump solidping and solidping-client to a SolidPing release (default: the latest).
# Both packages read pkgs/solidping/sources.json, so they always share one version.
#
#   pkgs/solidping/update.sh            # latest release
#   pkgs/solidping/update.sh 0.62.0     # a given release
set -euo pipefail

repo=fclairamb/solidping
dir="$(cd "$(dirname "$0")" && pwd)"

version="${1:-}"
if [ -z "$version" ]; then
  version="$(curl -fsSL "https://api.github.com/repos/$repo/releases/latest" | jq -r .tag_name)"
fi
version="${version#v}"

# Nix system -> release asset suffix.
platforms='{"x86_64-linux":"linux-amd64","aarch64-linux":"linux-arm64","riscv64-linux":"linux-riscv64","x86_64-darwin":"darwin-amd64","aarch64-darwin":"darwin-arm64"}'

# hashes <binary>: JSON object { system: SRI hash } from <binary>-checksums.txt.
hashes() {
  local bin="$1" sums
  sums="$(curl -fsSL "https://github.com/$repo/releases/download/v$version/$bin-checksums.txt")"
  jq -n --argjson platforms "$platforms" '$platforms | keys[]' -r | while read -r system; do
    local asset hex
    asset="$bin-$(jq -nr --argjson p "$platforms" --arg s "$system" '$p[$s]').gz"
    hex="$(awk -v a="$asset" '$2 == a { print $1 }' <<<"$sums")"
    [ -n "$hex" ] || { echo "missing $asset in $bin-checksums.txt" >&2; exit 1; }
    printf '%s sha256-%s\n' "$system" "$(xxd -r -p <<<"$hex" | base64)"
  done | jq -Rn '[inputs | split(" ") | { (.[0]): .[1] }] | add'
}

jq -n \
  --arg version "$version" \
  --argjson platforms "$platforms" \
  --argjson solidping "$(hashes solidping)" \
  --argjson sp "$(hashes sp)" \
  '{ version: $version, platforms: $platforms, hashes: { solidping: $solidping, sp: $sp } }' \
  > "$dir/sources.json"

echo "solidping, solidping-client: $version"
