#!/usr/bin/env -S nix shell -L nixpkgs#nix-prefetch-git nixpkgs#yq-go nixpkgs#jq -c bash
# shellcheck shell=bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../../_scripts/update-lib.sh"
package_name=piliplus

parse_args "$@"
setup_paths
lock_path=$(jq -r ".\"$package_name\".extract.\"pubspec.lock\"" _sources/generated.json)
read_source_info
check_stale

owner=$(jq -r ".\"$package_name\".src.owner" _sources/generated.json)
repo=$(jq -r ".\"$package_name\".src.repo" _sources/generated.json)

info_json=$(nix-prefetch-git --quiet --url "https://github.com/$owner/$repo" --rev "$version")

rev=$(jq -r .rev <<<"$info_json")
date_iso=$(jq -r .date <<<"$info_json")

# Fall back to 0 so --argjson always gets a number
if [[ -n $date_iso ]] && time_val=$(date -d "$date_iso" +%s 2>/dev/null); then
	:
else
	time_val=0
fi

# Authentication avoids GitHub's anonymous 60/hour limit; unauthenticated
# requests can return 403 without a Link header
curl_args=()
if [[ -n ${GITHUB_TOKEN-} ]]; then
	curl_args+=(-H "Authorization: Bearer $GITHUB_TOKEN")
fi
rev_count=$(curl -sS "${curl_args[@]}" -D - -o /dev/null "https://api.github.com/repos/$owner/$repo/commits?sha=$version&per_page=1" |
	tr -d '\r' |
	sed -n 's/^link: .*[\?&]page=\([0-9]\+\)>; rel="last".*/\1/p')

# No Link header means one page; keep rev_count a valid JSON number
if [[ -z $rev_count ]]; then
	rev_count=1
fi

convert_pubspec_lock "$lock_path"
fetch_git_hashes

jq -n \
	--arg version "$version" \
	--arg sourceSha256 "$source_sha256" \
	--arg rev "$rev" \
	--argjson time "$time_val" \
	--argjson revCount "$rev_count" \
	'{ version: $version, sourceSha256: $sourceSha256, rev: $rev, time: $time, revCount: $revCount }' >"$src_info"
