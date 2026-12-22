#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
# shellcheck source=SCRIPTDIR/../update-lib.sh
source ../update-lib.sh

current=$(source_field version)
echo "📌 Current version: $current"

# Prince publishes no GitHub releases; read the version from its download page.
download_page=$(curl -fsSL "https://www.princexml.com/download/") || die "Could not fetch the Prince download page"
latest=$(grep -oiE 'Prince [0-9]+(\.[0-9]+)*' <<<"$download_page" | head -1 | sed 's/[Pp]rince //' || true)
[ -n "$latest" ] || die "Could not determine the latest Prince version"
require_version "$latest"
echo "🏷️  Latest version: $latest"

if [ "$current" = "$latest" ]; then
	echo "✅ Already up to date"
	exit 0
fi

url="https://www.princexml.com/download/prince-${latest}-linux-generic"
echo "🔐 Prefetching x86_64 and aarch64 tarballs..."
hash_x86=$(prefetch_sri "$url-x86_64.tar.gz")
hash_aarch64=$(prefetch_sri "$url-aarch64.tar.gz")

jq -n --arg version "$latest" --arg x86 "$hash_x86" --arg aarch64 "$hash_aarch64" \
	'{version: $version, hashes: {"x86_64-linux": $x86, "aarch64-linux": $aarch64}}' >sources.json
echo "✅ Updated sources.json: $current -> $latest"
