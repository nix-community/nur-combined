#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
# shellcheck source=SCRIPTDIR/../update-lib.sh
source ../update-lib.sh

current=$(source_field version)
echo "📌 Current version: $current"
latest=$(github_latest_tag theinvisible/openfortigui)
echo "🏷️  Latest version: $latest"

if [ "$current" = "$latest" ]; then
	echo "✅ Already up to date"
	exit 0
fi

# fetchFromGitHub hashes the unpacked tarball, so prefetch it the same way.
# The openfortivpn source in default.nix is pinned separately and is not touched here.
echo "🔐 Prefetching the v$latest source tarball..."
hash=$(nix flake prefetch --json "github:theinvisible/openfortigui/v$latest" | jq -r '.hash')
require_sri "$hash"

jq -n --arg version "$latest" --arg hash "$hash" '{version: $version, hash: $hash}' >sources.json
echo "✅ Updated sources.json: $current -> $latest"
