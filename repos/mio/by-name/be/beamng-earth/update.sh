#!/usr/bin/env nix-shell
#! nix-shell -i bash -p git nix nixfmt
# shellcheck shell=bash

# Bumps BeamNG.Earth to the newest tag and refreshes both coupled pins: the
# fetchFromGitHub source hash and native/earthfast's cargoHash, which moves
# whenever upstream changes Cargo.lock.
#
# vX.Y.Z-beta tags are releases and the rolling vX.Y.Z-beta.dev.N tags are
# development snapshots; `sort -V` ranks a snapshot above its stable
# counterpart, so the newest one wins either way.
#
# An argument pins a specific tag instead, e.g.
# `update.sh 1.10.1-beta.dev.555`.
set -euo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root"
dir=by-name/be/beamng-earth
repo=https://github.com/TecnaGamer/BeamNG.Earth

if [ $# -ge 1 ]; then
    tag=v${1#v}
else
    tag=$(
        git ls-remote --tags --refs "$repo.git" |
            sed 's|.*refs/tags/||' |
            grep -E '^v[0-9]+\.[0-9]+\.[0-9]+-beta(\.dev\.[0-9]+)?$' |
            sort -V |
            tail -n 1
    )
    if [ -z "$tag" ]; then
        echo "update.sh: no vX.Y.Z-beta release tag found" >&2
        exit 1
    fi
fi
base=${tag#v}
base=${base%%-beta*}
tmp=$(mktemp -d)
cp "$dir/package.nix" "$tmp/package.nix"
updated=false
trap 'if ! $updated; then cp "$tmp/package.nix" "$dir/package.nix"; fi; rm -rf "$tmp"' EXIT
git -C "$tmp" init -q
git -C "$tmp" fetch -q --depth=1 "$repo.git" "refs/tags/$tag"
read -r rev date < <(git -C "$tmp" log -1 --format='%H %cs' FETCH_HEAD)
version="$base-unstable-$date"
echo "update.sh: $tag ($version)"
source_hash=$(nix-prefetch-url --unpack "$repo/archive/$rev.tar.gz")
source_hash=$(nix hash convert --hash-algo sha256 --to sri "$source_hash")
sed -i -E \
    -e "s|^  version = \".*\";$|  version = \"$version\";|" \
    -e "s|^  sourceTag = \".*\";$|  sourceTag = \"$tag\";|" \
    -e "s|^    hash = \".*\";$|    hash = \"$source_hash\";|" \
    "$dir/package.nix"

# Re-resolve the vendored crates hash against the new Cargo.lock. nix-update
# only knows the top-level src hash, so ask the earthfast derivation itself:
# fake the hash, build the fixed-output dependency, read the reported one.
old_hash=$(sed -n 's/^    cargoHash = "\(.*\)";$/\1/p' "$dir/package.nix" | head -n 1)
if [ -z "$old_hash" ]; then
    echo "update.sh: no cargoHash in $dir/package.nix" >&2
    exit 1
fi
sed -i 's/^    cargoHash = ".*";$/    cargoHash = lib.fakeHash;/' "$dir/package.nix"
system=$(nix eval --impure --raw --expr builtins.currentSystem)
if ! out=$(nix build --no-link ".#legacyPackages.$system.beamng-earth.earthfast.cargoDeps.vendorStaging" 2>&1); then
    new_hash=$(sed -n 's/.*got: *\(sha256-[A-Za-z0-9+/=]*\).*/\1/p' <<<"$out" | tail -n 1)
    if [ -z "$new_hash" ]; then
        sed -i "s|^    cargoHash = lib.fakeHash;$|    cargoHash = \"$old_hash\";|" "$dir/package.nix"
        echo "$out" >&2
        echo "update.sh: earthfast failed to build and reported no hash" >&2
        exit 1
    fi
    sed -i "s|^    cargoHash = lib.fakeHash;$|    cargoHash = \"$new_hash\";|" "$dir/package.nix"
fi

nixfmt "$dir/package.nix"
updated=true
