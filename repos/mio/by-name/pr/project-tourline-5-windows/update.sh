#!/usr/bin/env bash
# Bump project-tourline-5-windows to the latest GitHub release player ZIP.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root"
package=by-name/pr/project-tourline-5-windows/package.nix

current_version=$(sed -nE 's/^  version = "([^"]+)";/\1/p' "$package" | head -n 1)
if [ -z "$current_version" ]; then
  echo "update-project-tourline-5-windows: no version in $package" >&2
  exit 1
fi

tag=${1:-}
if [ -z "$tag" ]; then
  release=$(curl -fsSLI --retry 3 -o /dev/null -w '%{url_effective}' \
    https://github.com/mathewdouglas/Project-Tourline-5/releases/latest)
  tag=${release##*/}
fi
if [[ ! "$tag" =~ ^v[0-9]+(\.[0-9]+)+$ ]]; then
  echo "update-project-tourline-5-windows: no stable release found" >&2
  exit 1
fi
version=${tag#v}

echo "Current version: $current_version"
echo "Target version:  $version"
if [ "$current_version" = "$version" ]; then
  echo "project-tourline-5-windows is already up to date ($version)."
  exit 0
fi

url="https://github.com/mathewdouglas/Project-Tourline-5/releases/download/v${version}/project-tourline-5-v${version}-windows-x64.zip"
raw_hash=$(nix-prefetch-url "$url" | tail -n 1)
new_hash=$(nix hash convert --hash-algo sha256 --to sri "$raw_hash")

old_hash=$(sed -nE 's/^    hash = "([^"]+)";/\1/p' "$package" | head -n 1)
if [ -z "$old_hash" ]; then
  echo "update-project-tourline-5-windows: no source hash in $package" >&2
  exit 1
fi

sed -i "s/^  version = \"$current_version\";/  version = \"$version\";/" "$package"
sed -i "s|^    hash = \"$old_hash\";|    hash = \"$new_hash\";|" "$package"
nixfmt "$package"
echo "Successfully updated project-tourline-5-windows to $version ($new_hash)"
