#!/usr/bin/env bash

# Updates zed-blood, then pins the grammar to the revision in the extension.toml of the new release.

set -euo pipefail

head=$(git rev-parse HEAD)

nix-update --commit zed-blood

if [[ "$(git rev-parse HEAD)" == "$head" ]]; then
    exit 0
fi

version=$(nix eval --raw .#zed-blood.version)
src=$(nix build --no-link --print-out-paths .#zed-blood.src)
current=$(nix eval --raw .#zed-blood.grammar.rev)

latest=$(sed -n 's/^rev = "\([0-9a-f]\{40\}\)"$/\1/p' "$src/editors/zed/extension.toml")
if [[ ! "$latest" =~ ^[0-9a-f]{40}$ ]]; then
    printf 'blood %s does not pin one grammar revision in extension.toml\n' "$version" >&2
    exit 1
fi

if [[ "$latest" == "$current" ]]; then
    exit 0
fi

sed -i "s/$current/$latest/" packages/zed-blood/default.nix
nix-update --version=skip --custom-dep grammar zed-blood

# keep the grammar in the version update commit so they land in the same pull request
git commit --quiet --all --amend --no-edit
