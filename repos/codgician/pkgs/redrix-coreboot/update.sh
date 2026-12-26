#!/usr/bin/env nix-shell
#!nix-shell -i bash -p git nix nix-update gnused gawk coreutils
# shellcheck shell=bash

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
package=redrix-coreboot
path="pkgs/$package/default.nix"
branch=MrChromebox-2612
# The EDK2 commit this branch selected when the pin in default.nix was chosen.
reviewed_edk2=7b08bcafb3e46df1a8164780efc3c687512eff88

backup=$(mktemp)
cp "$path" "$backup"
cleanup() {
  status=$?
  if (( status != 0 )); then
    cp "$backup" "$path"
    echo "Update failed; restored the original coreboot pin." >&2
  fi
  rm -f "$backup"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

nix-update --flake "--version=branch=$branch" --src-only "$package"
revision=$(nix eval --raw ".#$package.src.rev")
version=$(bash tasks/firmware-version.sh "$package" "$revision")
sed -i -E "s/^  version = \"[^\"]+\";/  version = \"$version\";/" "$path"
source=$(nix build --no-link --print-out-paths ".#$package.src")

# Newer EDK2 commits can change what is measured, so moving that pin needs a
# person. Stop when coreboot selects another one.
selected=$(sed -nE '/^config EDK2_TAG_OR_REV$/,/^config /{
  s/^[[:space:]]*default "([^"]+)" if EDK2_REPO_MRCHROMEBOX$/\1/p
}' "$source/payloads/external/edk2/Kconfig")
if [[ "$selected" != "$reviewed_edk2" ]]; then
  echo "Coreboot $branch now selects EDK2 $selected instead of $reviewed_edk2." >&2
  echo "Review the EDK2 pin in $path, then update reviewed_edk2." >&2
  exit 1
fi
echo "Updated $package to $version"
