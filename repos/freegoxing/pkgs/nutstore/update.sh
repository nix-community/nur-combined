#!/usr/bin/env bash
# shellcheck shell=bash
set -euo pipefail

package_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
archive=$(mktemp)
trap 'rm -f "$archive"' EXIT

curl -fsSL --connect-timeout 15 --max-time 300 \
	'https://pkg-cdn.jianguoyun.com/static/exe/installer/nutstore_linux_dist_x86_64.tar.gz' \
	-o "$archive"
version=$(tar xOzf "$archive" conf/nutstore.properties | sed -n 's/^version=//p')
if [[ ! $version =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
	echo "Invalid upstream version: $version" >&2
	exit 1
fi
old_version=${UPDATE_NIX_OLD_VERSION:-$(sed -n 's/^  version = "\([^"]*\)";$/\1/p' "$package_dir/default.nix")}
if [[ -n $old_version && $version != "$old_version" &&
	$(printf '%s\n%s\n' "$version" "$old_version" | sort -V | head -n 1) == "$version" ]]; then
	echo "Refusing to downgrade from $old_version to $version" >&2
	exit 1
fi
hash=$(nix hash file "$archive")
sed -i -E \
	-e "s|^(  version = )\"[^\"]+\";|\1\"$version\";|" \
	-e "s|^(    hash = )\"sha256-[^\"]+\";|\1\"$hash\";|" \
	"$package_dir/default.nix"
