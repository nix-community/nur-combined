#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl dpkg gnused coreutils jq nix
# shellcheck shell=bash

set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
sources_file="$script_dir/sources.json"
repository_root="https://packages.microsoft.com/ubuntu"
package_path="prod/pool/main/m/mdatp"

old_ubuntu_version=$(jq -er .ubuntuVersion "$sources_file")
old_version=$(jq -er .version "$sources_file")

# The production pool also carries dogfood/insider builds as suffixed versions
# (e.g. 101.26102.0000-insiderfast); only plain production versions qualify.
mapfile -t ubuntu_versions < <(
    curl -fsSL "$repository_root/" \
        | sed -nE 's@.*href="\./?([0-9]+\.[0-9]+)/".*@\1@p' \
        | sort -Vr
)

new_ubuntu_version=""
new_version=""
checked_repos=0

for ubuntu_version in "${ubuntu_versions[@]}"; do
    if ! package_index=$(curl -fsSL "$repository_root/$ubuntu_version/$package_path/" 2>/dev/null); then
        continue
    fi

    unset arm64_versions
    declare -A arm64_versions=()
    while IFS= read -r arm64_ver; do
        [[ -n "$arm64_ver" ]] && arm64_versions["$arm64_ver"]=1
    done < <(
        printf '%s\n' "$package_index" \
            | sed -nE 's@.*href="\./?mdatp_([0-9]+(\.[0-9]+)+)_arm64\.deb".*@\1@p'
    )

    while IFS= read -r candidate; do
        # Require both amd64 and arm64 production packages to be published.
        if [[ -z "${arm64_versions[$candidate]:-}" ]]; then
            continue
        fi

        if [[ -z "$new_version" ]] || dpkg --compare-versions "$candidate" gt "$new_version"; then
            new_ubuntu_version="$ubuntu_version"
            new_version="$candidate"
        fi
    done < <(
        printf '%s\n' "$package_index" \
            | sed -nE 's@.*href="\./?mdatp_([0-9]+(\.[0-9]+)+)_amd64\.deb".*@\1@p'
    )

    # Checking the two newest Ubuntu pools that carry mdatp avoids probing
    # dozens of EOL releases while still covering a newly opened LTS repo.
    checked_repos=$((checked_repos + 1))
    if (( checked_repos >= 2 )) && [[ -n "$new_version" ]]; then
        break
    fi
done

if [[ -z "$new_ubuntu_version" || -z "$new_version" ]]; then
    echo "Error: Could not resolve an mdatp release" >&2
    exit 1
fi

if [[ "$old_version" == "$new_version" ]]; then
    echo "Current Ubuntu $old_ubuntu_version package $old_version is up-to-date"
    exit 0
fi

prefetch_hash() {
    local arch="$1"
    local url="$repository_root/$new_ubuntu_version/$package_path/mdatp_${new_version}_${arch}.deb"
    nix --extra-experimental-features nix-command store prefetch-file --json --hash-type sha256 "$url" \
        | jq -er .hash
}

echo "Updating mdatp: Ubuntu $old_ubuntu_version/$old_version -> Ubuntu $new_ubuntu_version/$new_version"

hash_x86_64=$(prefetch_hash amd64)
hash_aarch64=$(prefetch_hash arm64)

tmp_file=$(mktemp)
trap 'rm -f "$tmp_file"' EXIT

jq -n \
    --arg version "$new_version" \
    --arg ubuntuVersion "$new_ubuntu_version" \
    --arg x86_64 "$hash_x86_64" \
    --arg aarch64 "$hash_aarch64" \
    '{
        version: $version,
        ubuntuVersion: $ubuntuVersion,
        hashes: {
            "x86_64-linux": $x86_64,
            "aarch64-linux": $aarch64
        }
    }' > "$tmp_file"

mv "$tmp_file" "$sources_file"

echo "Updated mdatp to Ubuntu $new_ubuntu_version package $new_version"
