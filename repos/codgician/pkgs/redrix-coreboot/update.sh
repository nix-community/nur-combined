#!/usr/bin/env nix-shell
#!nix-shell -i bash -p git nix nix-update gnused gawk coreutils
# shellcheck shell=bash

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
package=redrix-coreboot
path="pkgs/$package/default.nix"

# Keep the source and payload pins together, including when fetching fails.
backup=$(mktemp)
work=$(mktemp -d)
cp "$path" "$backup"
cleanup() {
  status=$?
  if (( status != 0 )); then
    cp "$backup" "$path"
    echo "Update failed; restored the original coreboot and EDK2 pins." >&2
  fi
  rm -rf "$backup" "$work"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

nix-update --flake --version=branch=my --src-only "$package"
revision=$(nix eval --raw ".#$package.src.rev")
version=$(bash tasks/firmware-version.sh "$package" "$revision")
sed -i -E "s/^  version = \"[^\"]+\";/  version = \"$version\";/" "$path"
echo "Updated $package to $version"
source=$(nix build --no-link --print-out-paths ".#$package.src")

# Redrix normally inherits MrChromebox's default. Honor an explicit board pin
# as well; read the selected reference from the immutable coreboot source.
selector=$(sed -nE 's/^CONFIG_EDK2_TAG_OR_REV="([^"]+)"$/\1/p' \
  "$source/configs/adl/config.redrix.uefi")
if [[ -z "$selector" ]]; then
  selector=$(sed -nE '/^config EDK2_TAG_OR_REV$/,/^config /{
    s/^[[:space:]]*default "([^"]+)" if EDK2_REPO_MRCHROMEBOX$/\1/p
  }' "$source/payloads/external/edk2/Kconfig")
fi

# Forkit composes codgician/edk2 my-mrchromebox from one MrChromebox branch.
# Only an origin/<branch> selector can name the branch it must be composed from.
if [[ ! "$selector" =~ ^origin/([[:alnum:]_.-]+(/[[:alnum:]_.-]+)*)$ ]]; then
  echo "Coreboot selects EDK2 $selector, not a MrChromebox branch" >&2
  exit 1
fi
branch=${BASH_REMATCH[1]}

# Fetch commit history only. Forkit-generated commits sit on the source commit,
# each naming the upstream branch it was applied to; that source commit must
# belong to the branch coreboot selects.
git init --bare -q "$work/edk2"
git -C "$work/edk2" fetch --quiet --filter=tree:0 --no-tags \
  https://github.com/codgician/edk2 "+refs/heads/my-mrchromebox:refs/fork/target"
git -C "$work/edk2" fetch --quiet --filter=tree:0 --no-tags \
  https://github.com/MrChromebox/edk2 "+refs/heads/$branch:refs/upstream/source"
pin=$(git -C "$work/edk2" rev-parse refs/fork/target)
base=$pin
while applied=$(git -C "$work/edk2" log -1 \
    --format='%(trailers:key=Forkit-Applied-To,valueonly,separator=%x2C)' "$base") \
  && [[ -n "$applied" ]]; do
  if [[ "$applied" != "$branch" ]]; then
    echo "my-mrchromebox commit $base was applied to $applied, not $branch" >&2
    exit 1
  fi
  base=$(git -C "$work/edk2" rev-parse "$base^")
done
if ! git -C "$work/edk2" merge-base --is-ancestor "$base" refs/upstream/source; then
  echo "my-mrchromebox ($pin) is not composed from MrChromebox/edk2 $branch" >&2
  exit 1
fi

old_pin=$(sed -nE "/edk2 = fetchFromGitHub/,/^  };/s/^[[:space:]]*rev = \"([^\"]+)\";/\1/p" "$path")
if [[ "$pin" != "$old_pin" ]]; then
  sed -i -E "/edk2 = fetchFromGitHub/,/^  };/s/^[[:space:]]*rev = \"[^\"]+\";/    rev = \"$pin\";/" "$path"
  nix-update --flake --version=skip --no-src --custom-dep edk2 "$package"
  echo "Updated EDK2 my-mrchromebox: $old_pin -> $pin (MrChromebox $branch at $base)"
else
  echo "EDK2 is up to date at $pin (MrChromebox $branch at $base)"
fi
old_selector=$(sed -nE 's/^  edk2Selector = "([^"]+)";$/\1/p' "$path")
if [[ "$selector" != "$old_selector" ]]; then
  sed -i -E "s|^  edk2Selector = \"[^\"]+\";|  edk2Selector = \"$selector\";|" "$path"
  echo "Updated EDK2 configuration reference: $old_selector -> $selector"
fi
