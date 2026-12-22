#!/usr/bin/env bash
# Update every Craft app pin from upstream releases.
# Reads each release's SHA256SUMS.txt so pinned hashes match the published
# ones byte for byte. Run from anywhere; rewrites <app>/sources.json.
set -euo pipefail

cd "$(dirname "$0")"
# shellcheck source=SCRIPTDIR/../update-lib.sh
source ../update-lib.sh

for sources in */sources.json; do
	app=${sources%/sources.json}
	current=$(jq -r '.version' "$sources")
	latest=$(github_latest_tag "storytold/$app")

	if [ "$current" = "$latest" ]; then
		echo "✅ $app: $current (up to date)"
		continue
	fi

	sums=$(curl -fsSL "https://github.com/storytold/$app/releases/download/v$latest/SHA256SUMS.txt") ||
		die "$app: could not download SHA256SUMS.txt for v$latest"
	sha_x86=$(awk '$2 ~ /linux-x86_64\.tar\.gz$/ {print $1}' <<<"$sums" | head -1)
	sha_aarch64=$(awk '$2 ~ /linux-aarch64\.tar\.gz$/ {print $1}' <<<"$sums" | head -1)
	require_sha256 "$sha_x86"
	require_sha256 "$sha_aarch64"

	jq -n --arg version "$latest" --arg x86 "$sha_x86" --arg aarch64 "$sha_aarch64" \
		'{version: $version, "x86_64-linux": $x86, "aarch64-linux": $aarch64}' >"$sources"
	echo "⬆️  $app: $current -> $latest"
done
