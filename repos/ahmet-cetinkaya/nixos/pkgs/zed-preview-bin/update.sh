#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
# shellcheck source=SCRIPTDIR/../update-lib.sh
source ../update-lib.sh

current=$(source_field version)
echo "📌 Current version: $current"
latest=$(github_latest_tag zed-industries/zed --prerelease)
echo "🏷️  Latest version: $latest"

if [ "$current" = "$latest" ]; then
	echo "✅ Already up to date"
	exit 0
fi

url="https://github.com/zed-industries/zed/releases/download/v${latest}"
echo "🔐 Prefetching x86_64 and aarch64 tarballs..."
hash_x86=$(prefetch_sri "$url/zed-linux-x86_64.tar.gz")
hash_aarch64=$(prefetch_sri "$url/zed-linux-aarch64.tar.gz")

jq -n --arg version "$latest" --arg x86 "$hash_x86" --arg aarch64 "$hash_aarch64" \
	'{version: $version, hashes: {"x86_64-linux": $x86, "aarch64-linux": $aarch64}}' >sources.json
echo "✅ Updated sources.json: $current -> $latest"
