#!/usr/bin/env bash
# Shared helpers for the per-package update.sh scripts.

parse_args() {
	force=false
	if [[ ${1-} == "-f" || ${1-} == "--force" ]]; then
		force=true
	fi
}

setup_paths() {
	# BASH_SOURCE[0] is this library, BASH_SOURCE[1] the calling script
	SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[1]}")" >/dev/null 2>&1 && pwd)
	REPO_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)
	cd "$REPO_ROOT" || exit
	package_dir=$SCRIPT_DIR
	src_info=$package_dir/src-info.json
	pubspec_lock_json=$package_dir/pubspec.lock.json
	git_hashes_json=$package_dir/git-hashes.json
}

# shellcheck disable=SC2034,SC2154
read_source_info() {
	version=$(jq -r ".\"$package_name\".src.rev" _sources/generated.json)
	source_sha256=$(jq -r ".\"$package_name\".src.sha256" _sources/generated.json)
	if [[ -z $source_sha256 || $source_sha256 == "null" ]]; then
		echo "Failed to read source sha256 from _sources/generated.json."
		exit 1
	fi
}

check_stale() {
	if [[ -f $src_info && $force != true ]]; then
		local old_source_sha256
		old_source_sha256=$(jq -r '.sourceSha256 // empty' "$src_info" || true)
		if [[ -n $old_source_sha256 && $old_source_sha256 == "$source_sha256" ]]; then
			echo "src-info.json is up to date (sourceSha256=$source_sha256), skipping."
			exit 0
		fi
	fi
}

nix_build_hash() {
	local expr="$1"
	local label="$2"
	# fd3 keeps nix's real stdout so it reaches the terminal while stderr
	# (including -L build logs) joins the extraction pipeline. A wrong hash
	# makes nix build fail; || true preserves the "got:" line that reports it.
	exec 3>&1

	echo "$label build output is:"
	extracted_hash=$(
		{ nix build -L --impure --expr "$expr" 2>&1 1>&3 || true; } |
			tee /dev/stderr |
			tr -s ' ' |
			grep -Po "got: \K.+$" || true
	)
	exec 3>&-
	if [ -z "$extracted_hash" ]; then
		echo "Failed to extract hash from build output."
		exit 1
	fi
	echo "$label hash is: $extracted_hash"
}

convert_pubspec_lock() {
	local lock_path="$1"
	yq eval --output-format=json --prettyPrint "_sources/$lock_path" >"$pubspec_lock_json"
}

fetch_git_hashes() {
	local script
	script=$(nix eval --raw nixpkgs#dart.fetchGitHashesScript 2>/dev/null || true)
	if [[ -z $script ]]; then
		echo "Failed to evaluate nixpkgs#dart.fetchGitHashesScript." >&2
		exit 1
	fi
	"$script" -i "$pubspec_lock_json" -o "$git_hashes_json"
}
