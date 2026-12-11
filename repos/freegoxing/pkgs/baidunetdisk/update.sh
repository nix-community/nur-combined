#!/usr/bin/env bash
# shellcheck shell=bash
set -euo pipefail

download_url=$(curl -fsSL --connect-timeout 15 --max-time 60 'https://pan.baidu.com/disk/cmsdata?do=client&adCode=1' |
	jq -er 'select(.errorno == 0) | .linux.url_1 | select(type == "string" and length > 0)')
if [[ ! $download_url =~ ^https://pkg-ant\.baidu\.com/issue/netdisk/LinuxGuanjia/([0-9]+(\.[0-9]+)+)/baidunetdisk_([0-9]+(\.[0-9]+)+)_amd64\.deb$ ]] ||
	[[ ${BASH_REMATCH[1]} != "${BASH_REMATCH[3]}" ]]; then
	echo "Unexpected official Linux deb URL: $download_url" >&2
	exit 1
fi
NEW_VERSION=${BASH_REMATCH[1]}
if [[ -n ${UPDATE_NIX_OLD_VERSION:-} && $NEW_VERSION != "$UPDATE_NIX_OLD_VERSION" &&
	$(printf '%s\n%s\n' "$NEW_VERSION" "$UPDATE_NIX_OLD_VERSION" | sort -V | head -n 1) == "$NEW_VERSION" ]]; then
	echo "Refusing to downgrade from $UPDATE_NIX_OLD_VERSION to $NEW_VERSION" >&2
	exit 1
fi

# Migrate the old download URL before nix-update calculates the new hash.
package_file="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/default.nix"
# The version expressions are literal Nix interpolation, not shell variables.
# shellcheck disable=SC2016
old_url='http://wppkg.baidupcs.com/issue/netdisk/Linuxguanjia/${version}/baidunetdisk_${version}_amd64.deb'
# shellcheck disable=SC2016
new_url='https://pkg-ant.baidu.com/issue/netdisk/LinuxGuanjia/${version}/baidunetdisk_${version}_amd64.deb'
if grep -Fq "$old_url" "$package_file"; then
	sed -i 's@http://wppkg\.baidupcs\.com/issue/netdisk/Linuxguanjia/@https://pkg-ant.baidu.com/issue/netdisk/LinuxGuanjia/@' "$package_file"
elif ! grep -Fq "$new_url" "$package_file"; then
	echo "Unrecognized package download URL in $package_file" >&2
	exit 1
fi
exec nix-update "$UPDATE_NIX_ATTR_PATH" --version "$NEW_VERSION"
