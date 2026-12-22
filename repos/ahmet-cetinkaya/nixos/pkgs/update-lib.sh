#!/usr/bin/env bash
# Shared helpers for pkgs/*/update.sh. Source this file; do not run it.
#
# Every value written into a package's sources.json passes one of the
# require_* checks first, so a malformed upstream tag or checksum stops the
# update instead of landing in Nix code.

readonly GITHUB_API="https://api.github.com"

die() {
	echo "❌ $*" >&2
	exit 1
}

require_version() {
	[[ $1 =~ ^[0-9][0-9A-Za-z.+-]*$ ]] || die "Unexpected version string: '$1'"
}

require_sri() {
	[[ $1 =~ ^sha256-[A-Za-z0-9+/]{43}=$ ]] || die "Unexpected SRI hash: '$1'"
}

require_sha256() {
	[[ $1 =~ ^[0-9a-f]{64}$ ]] || die "Unexpected SHA-256 hex digest: '$1'"
}

# GET an api.github.com path. GITHUB_TOKEN, when set, goes only to this host.
github_api() {
	local path="$1" response status
	local -a auth=()
	if [ -n "${GITHUB_TOKEN:-}" ]; then
		auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
	fi
	response=$(curl -sSL "${auth[@]}" -w '\n%{http_code}' "$GITHUB_API/$path") ||
		die "GitHub API request failed: $path"
	status=${response##*$'\n'}
	case "$status" in
	200) printf '%s\n' "${response%$'\n'*}" ;;
	403 | 429) die "GitHub API refused $path (HTTP $status), most likely the rate limit. Set GITHUB_TOKEN to raise it." ;;
	*) die "GitHub API returned HTTP $status for $path" ;;
	esac
}

# Print the newest release version of owner/repo without its leading "v".
# Pass --prerelease to take the newest prerelease instead of the latest release.
github_latest_tag() {
	local repo="$1" tag
	if [ "${2:-}" = "--prerelease" ]; then
		tag=$(github_api "repos/$repo/releases" | jq -r '[.[] | select(.prerelease)][0].tag_name // empty')
	else
		tag=$(github_api "repos/$repo/releases/latest" | jq -r '.tag_name // empty')
	fi
	[ -n "$tag" ] || die "No release tag found for $repo"
	tag=${tag#v}
	require_version "$tag"
	printf '%s\n' "$tag"
}

# Download a URL into the Nix store and print its SRI hash.
prefetch_sri() {
	local hash
	hash=$(nix store prefetch-file --json "$1" | jq -r '.hash')
	require_sri "$hash"
	printf '%s\n' "$hash"
}

# Print one field of ./sources.json, for example "version".
source_field() {
	jq -r --arg field "$1" '.[$field]' sources.json
}

# Move ./sources.json ({version, hash}) to the latest GitHub release of repo.
# url_template is the release asset URL with @VERSION@ where the version goes.
update_github_asset() {
	local repo="$1" url_template="$2" current latest hash
	current=$(source_field version)
	echo "📌 Current version: $current"
	latest=$(github_latest_tag "$repo")
	echo "🏷️  Latest version: $latest"
	if [ "$current" = "$latest" ]; then
		echo "✅ Already up to date"
		return 0
	fi
	echo "🔐 Prefetching ${url_template##*/}..."
	hash=$(prefetch_sri "${url_template//@VERSION@/$latest}")
	jq -n --arg version "$latest" --arg hash "$hash" '{version: $version, hash: $hash}' >sources.json
	echo "✅ Updated sources.json: $current -> $latest"
}
