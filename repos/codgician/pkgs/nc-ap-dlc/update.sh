#!/usr/bin/env nix-shell
#!nix-shell -i bash -p coreutils curl git gnused jq nix python3 unzip
# shellcheck shell=bash

# No server lists the versions of this image, but every ChromeOS release records
# the one it uses. Read it from the newest stable recovery image, which means
# downloading up to 2.8 GB; the download stops as soon as the record is found.

set -euo pipefail

# CI runs all updaters every day, while this library stays the same for years.
if [[ "${GITHUB_ACTIONS:-}" == true && "$(date -u +%d)" != 01 ]]; then
  echo "nc-ap-dlc: CI looks for updates on the first day of each month"
  exit 0
fi

package="$(git rev-parse --show-toplevel)/pkgs/nc-ap-dlc"
old_version=$(sed -nE 's/^  version = "([^"]+)";$/\1/p' "$package/default.nix")

read -r chromeos url < <(
  curl -fsSL https://dl.google.com/dl/edgedl/chromeos/recovery/recovery2.json \
    | jq -er '[.[] | select(.channel == "STABLE" and (.file | test("_brya_")))]
        | max_by(.version | split(".") | map(tonumber))
        | "\(.version) \(.url)"'
)

echo "nc-ap-dlc: reading ChromeOS $chromeos"
# The pipe breaks on purpose once the record is found.
metadata=$(
  set +o pipefail
  curl -fsL "$url" | funzip | python3 "$package/dlc-metadata.py" nc-ap-dlc
)
uri=$(jq -er '.manifest["artifacts-meta"].uri' <<< "$metadata")
if [[ ! "$uri" =~ ^dlc/prod-dlc-images/dlc-images/nc-ap-dlc/package/([0-9A-Za-z.-]+)-amd64-march_x86-64$ ]]; then
  echo "nc-ap-dlc: unexpected image location: $uri" >&2
  exit 1
fi
new_version=${BASH_REMATCH[1]}

if [[ "$(printf '%s\n' "$old_version" "$new_version" | sort -V | tail -n1)" == "$old_version" ]]; then
  echo "nc-ap-dlc: $old_version is up to date"
  exit 0
fi

new_hash=$(nix --extra-experimental-features nix-command hash convert --hash-algo sha256 --to sri \
  "$(jq -er '.manifest["image-sha256-hash"]' <<< "$metadata")")
sed -i -E \
  -e "s|^(  version = )\"[^\"]+\";|\1\"$new_version\";|" \
  -e "/^  src = fetchurl/,/^  };/s|hash = \"[^\"]+\";|hash = \"$new_hash\";|" \
  "$package/default.nix"
echo "nc-ap-dlc: $old_version -> $new_version"
