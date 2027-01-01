#!/usr/bin/env nix-shell
#!nix-shell -i bash -p bash coreutils curl gnugrep jq nix
# shellcheck shell=bash
#
# Regenerates sources.json from the newest release on dl.defined.net, using the
# .sha256 file upstream publishes next to each binary.
#
# Run from the NixOS/ directory (scripts/nix-update.sh does this). The script
# itself is copied into the Nix store, so sources.json can't be found relative
# to "$0".

set -euo pipefail

sources="pkgs/by-name/dnclient/sources.json"
if ! [ -e "$sources" ]; then
  echo "Unable to find $sources; run this from the NixOS/ directory" >&2
  exit 1
fi

base="https://dl.defined.net/stable/binaries/dnclient"

fetch() {
  curl --fail --silent --show-error --location --retry 3 "$1"
}

old_version="$(jq -r .version "$sources")"
# Only plain x.y.z directories, so pre-releases are ignored
new_version="$(fetch "$base/index.html" \
  | grep --only-matching --perl-regexp 'href="v\K\d+\.\d+\.\d+(?=/)' \
  | sort --version-sort \
  | tail --lines=1)"

if [ "$old_version" = "$new_version" ]; then
  echo "dnclient is up to date ($old_version)"
  exit 0
fi

echo "dnclient: $old_version -> $new_version"

# package.nix maps Nix systems to these names, so the set is kept as it is. A
# platform that upstream drops fails the download below.
mapfile -t platforms < <(jq -r '.hashes | keys[]' "$sources")

hashes='{}'
for platform in "${platforms[@]}"; do
  hex="$(fetch "$base/v$new_version/$platform/dnclient.sha256")"
  if ! [[ "$hex" =~ ^[0-9a-f]{64}$ ]]; then
    echo "Unexpected checksum for $platform: $hex" >&2
    exit 1
  fi
  sri="$(nix-hash --to-sri --type sha256 "$hex")"
  hashes="$(jq --arg p "$platform" --arg h "$sri" '.[$p] = $h' <<<"$hashes")"
done

json="$(jq --null-input --arg version "$new_version" --argjson hashes "$hashes" \
  '{version: $version, hashes: $hashes}')"
printf '%s\n' "$json" >"$sources"
