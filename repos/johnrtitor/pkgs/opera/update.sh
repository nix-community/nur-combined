#!/usr/bin/env bash
set -euo pipefail

# Bump version + hash in default.nix to the newest Opera stable release
# that actually ships a Linux amd64 .deb (some listed versions are
# Windows/macOS-only and 404 on Linux). Adapted from opera-flake's update.sh.
cd "$(dirname "${BASH_SOURCE[0]}")"

BASE="https://download3.operacdn.com/ftp/pub/opera/desktop/"

versions=$(curl -s "$BASE" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' | sort -uV -r)

for version in $versions; do
  url="${BASE}${version}/linux/opera-stable_${version}_amd64.deb"
  if [ "$(curl -s -o /dev/null -w '%{http_code}' -I "$url")" != "200" ]; then
    continue
  fi
  hash=$(nix hash convert --hash-algo sha256 --to sri "$(nix-prefetch-url --type sha256 "$url")")
  sed -i "s/version = \".*\";/version = \"${version}\";/" default.nix
  sed -i "s|hash = \"sha256-.*\";|hash = \"${hash}\";|" default.nix
  echo "Updated to Opera ${version} (${hash})"
  exit 0
done

echo "No usable Opera version found under ${BASE}" >&2
exit 1
