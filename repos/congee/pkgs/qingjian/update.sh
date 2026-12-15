#!/usr/bin/env bash
# Bump qingjian. nix-update alone is not enough: the bundled dictionaries and
# models are pinned separately by upstream's tools/release/{dicts,models}.lock,
# which this copies into data.json along with each model's download parts.
# Usage: ./update.sh [--commit]
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"
nix_file=pkgs/qingjian/default.nix
data_file=pkgs/qingjian/data.json

old_version="$(sed -n 's/^  version = "\(.*\)";$/\1/p' "$nix_file")"
# Data releases live in other repos; only follow app tags.
nix-shell -p nix-update --run "nix-update qingjian --version-regex 'v(\d+\.\d+\.\d+)$'"
new_version="$(sed -n 's/^  version = "\(.*\)";$/\1/p' "$nix_file")"

if [ "$new_version" = "$old_version" ]; then
  echo "qingjian is up to date: $old_version"
  exit 0
fi

raw="https://raw.githubusercontent.com/qingjian-team/qingjian/v${new_version}/tools/release"
models="https://github.com/qingjian-team/qingjian-models/releases/download"

# Lock lines: `<tag> = <sha256> <installed file> [platforms...]`
locked() { curl -fsSL "$raw/$1" | grep -v -e '^#' -e '^[[:space:]]*$'; }

dicts="$(locked dicts.lock | while read -r tag _ sha _; do
  # The asset is <id>.qjz, the id being the tag minus its -vX.Y.Z
  jq -n --arg tag "$tag" --arg id "${tag%-v*}" --arg sha256 "$sha" '{$tag, $id, $sha256}'
done | jq -s .)"

models_json="$(locked models.lock | while read -r tag _ sha _ platforms; do
  manifest="$(curl -fsSL "$models/$tag/manifest.json")"
  if [ "$(jq -r .archive.sha256 <<<"$manifest")" != "$sha" ]; then
    echo "error: $tag manifest.json disagrees with models.lock" >&2
    exit 1
  fi
  jq -n --arg tag "$tag" --arg sha256 "$sha" --arg platforms "$platforms" --argjson manifest "$manifest" \
    '{$tag, $sha256, platforms: ($platforms | split(" ") | map(select(. != ""))),
      parts: [$manifest.parts[] | {name, sha256}]}'
done | jq -s .)"

jq -n --argjson dicts "$dicts" --argjson models "$models_json" '{$dicts, $models}' > "$data_file"

subject="qingjian: $old_version -> $new_version"
echo "$subject"
if [ "${1:-}" = "--commit" ]; then
  git commit -m "$subject" -- "$nix_file" "$data_file"
fi
