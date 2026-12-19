#!/usr/bin/env nix-shell
#!nix-shell -i bash -p bash curl git jq nix nix-prefetch-git
# shellcheck shell=bash
set -euo pipefail

repo="https://github.com/bb-yi/blender"
raw="https://raw.githubusercontent.com/bb-yi/blender"
package_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)
src_info="$package_dir/src-info.json"
deps_info="$package_dir/deps-info.json"

force=false
if [[ ${1-} == "-f" || ${1-} == "--force" ]]; then
	force=true
fi

# Track release tags instead of the development branch. Tags are named
# v<version>-npr-port-win64-<sha>-<YYYYMMDD>-<HHMMSS>; sort by the
# timestamp to pick the newest one.
tags=$(git ls-remote --tags --refs "$repo" 'refs/tags/v*-npr-port-*' | awk '{ print $2 }' | sed 's#refs/tags/##')
if [[ -z $tags ]]; then
	echo "No release tags found for $repo." >&2
	exit 1
fi

timestamped=$(grep -E -- '-[0-9]{8}-[0-9]{6}$' <<<"$tags" || true)
if [[ -n $timestamped ]]; then
	tag=$(awk -F- '{ print $(NF-1) "-" $NF "\t" $0 }' <<<"$timestamped" | sort | tail -n 1 | cut -f2)
else
	tag=$(sort -V <<<"$tags" | tail -n 1)
fi

rev=$(git ls-remote "$repo" "refs/tags/$tag^{}" | cut -f1)
if [[ -z $rev ]]; then
	rev=$(git ls-remote "$repo" "refs/tags/$tag" | cut -f1)
fi
if [[ -z $rev ]]; then
	echo "Failed to resolve release tag $tag." >&2
	exit 1
fi

if [[ $force != true && -f $src_info && -f $deps_info && $(jq -r '.rev // empty' "$src_info") == "$rev" ]]; then
	echo "blender-npr-port is up to date ($tag)."
	exit 0
fi

# The hash excludes submodules: upstream sets "update = none" for all of them
# and the nixpkgs build uses system libraries, matching package.nix.
prefetch=$(nix-prefetch-git --fetch-lfs --url "$repo" --rev "$rev")
hash=$(jq -r '.hash' <<<"$prefetch")
date=$(jq -r '.date[0:10]' <<<"$prefetch")

version=$(
	curl -fsSL "$raw/$rev/source/blender/blenkernel/BKE_blender_version.h" |
		awk '
			/^#define BLENDER_VERSION / { v = $3 }
			/^#define BLENDER_VERSION_PATCH / { p = $3 }
			END { printf "%d.%d.%d\n", int(v / 100), v % 100, p + 0 }
		'
)

versions=$(curl -fsSL "$raw/$rev/build_files/build_environment/cmake/versions.cmake")
buildbot=$(curl -fsSL "$raw/$rev/build_files/buildbot/config/blender_version.cmake")

cmake_value() {
	local content=$1
	local name=$2
	local value
	value=$(awk -v name="$name" '$1 == "set(" name { sub(/\)$/, "", $2); print $2; exit }' <<<"$content")
	if [[ -z $value ]]; then
		echo "Failed to read $name from upstream CMake files." >&2
		exit 1
	fi
	printf '%s\n' "$value"
}

jolt_version=$(cmake_value "$versions" JOLT_VERSION)
otio_rev=$(cmake_value "$versions" OPENTIMELINEIO_VERSION)
ktx_version=$(cmake_value "$versions" KTX_VERSION)
dlss_version=$(cmake_value "$buildbot" DLSS_VERSION)

otio_version=$(
	curl -fsSL "https://raw.githubusercontent.com/AcademySoftwareFoundation/OpenTimelineIO/$otio_rev/src/opentimelineio/version.h" |
		awk '
			/^#define OPENTIMELINEIO_VERSION_MAJOR / { major = $3 }
			/^#define OPENTIMELINEIO_VERSION_MINOR / { minor = $3 }
			/^#define OPENTIMELINEIO_VERSION_PATCH / { patch = $3 }
			END { printf "%d.%d.%d\n", major, minor, patch }
		'
)

prefetch_hash() {
	nix store prefetch-file --unpack --json "$1" | jq -r '.hash'
}

jolt_hash=$(prefetch_hash "https://github.com/jrouwe/JoltPhysics/archive/refs/tags/v${jolt_version}.tar.gz")
dlss_hash=$(prefetch_hash "https://github.com/NVIDIA/DLSS/archive/refs/tags/v${dlss_version}.tar.gz")
otio_hash=$(prefetch_hash "https://github.com/AcademySoftwareFoundation/OpenTimelineIO/archive/${otio_rev}.tar.gz")

jq -n \
	--arg jolt_version "$jolt_version" \
	--arg jolt_hash "$jolt_hash" \
	--arg dlss_version "$dlss_version" \
	--arg dlss_hash "$dlss_hash" \
	--arg otio_version "$otio_version" \
	--arg otio_rev "$otio_rev" \
	--arg otio_hash "$otio_hash" \
	--arg ktx_version "$ktx_version" \
	'{
		jolt: { version: $jolt_version, hash: $jolt_hash },
		dlss: { version: $dlss_version, hash: $dlss_hash },
		otio: { version: $otio_version, rev: $otio_rev, hash: $otio_hash },
		ktx: { version: $ktx_version }
	}' >"$deps_info"

jq -n \
	--arg rev "$rev" \
	--arg hash "$hash" \
	--arg date "$date" \
	--arg version "$version" \
	--arg tag "$tag" \
	'{ rev: $rev, hash: $hash, date: $date, version: $version, tag: $tag }' >"$src_info"

echo "blender-npr-port updated to $version ($tag, $rev)."
echo "  Jolt $jolt_version, DLSS $dlss_version, OpenTimelineIO $otio_version, KTX $ktx_version"
