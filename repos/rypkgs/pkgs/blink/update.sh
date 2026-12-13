#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl jq git coreutils gnused nix gawk

# shellcheck shell=bash
set -euo pipefail

cd "$(dirname "$0")"
REPO_ROOT=$(git rev-parse --show-toplevel)

OWNER="prayag17"
REPO="Blink"

if [ -n "${GITHUB_TOKEN:-}" ]; then
    AUTH_HEADER="Authorization: token $GITHUB_TOKEN"
else
    AUTH_HEADER=""
fi

# Get latest release tag
echo "Fetching latest release..."
if [ -n "$AUTH_HEADER" ]; then
    LATEST_TAG=$(curl -s -H "$AUTH_HEADER" "https://api.github.com/repos/$OWNER/$REPO/releases/latest" | jq -r '.tag_name')
else
    LATEST_TAG=$(curl -s "https://api.github.com/repos/$OWNER/$REPO/releases/latest" | jq -r '.tag_name')
fi

if [ "$LATEST_TAG" = "null" ] || [ -z "$LATEST_TAG" ]; then
    echo "Could not fetch latest release, trying tags..."
    if [ -n "$AUTH_HEADER" ]; then
        LATEST_TAG=$(curl -s -H "$AUTH_HEADER" "https://api.github.com/repos/$OWNER/$REPO/tags" | jq -r '.[0].name')
    else
        LATEST_TAG=$(curl -s "https://api.github.com/repos/$OWNER/$REPO/tags" | jq -r '.[0].name')
    fi
fi

# Strip 'v' prefix for version
LATEST_VERSION="${LATEST_TAG#v}"

if [[ ! "$LATEST_VERSION" =~ ^[0-9][0-9A-Za-z.+-]*$ ]]; then
    echo "ERROR: Could not resolve a valid release tag for $OWNER/$REPO" >&2
    exit 1
fi

# Get current version
CURRENT_VERSION=$(grep -oP '(?<=version = ")[^"]*' default.nix)

echo "Current version: $CURRENT_VERSION"
echo "Latest version:  $LATEST_VERSION"

if [ "$CURRENT_VERSION" = "$LATEST_VERSION" ]; then
    echo "Already up to date!"
    exit 0
fi

echo "Updating from $CURRENT_VERSION to $LATEST_VERSION..."

# Prefetch new source hash
echo "Prefetching source..."
# Hash the unpacked archive, as fetchFromGitHub does for these packages.
NEW_SRC_HASH=$(nix --extra-experimental-features nix-command store prefetch-file \
    --json --unpack --name source \
    "https://codeload.github.com/$OWNER/$REPO/tar.gz/refs/tags/$LATEST_TAG" \
    | jq -er '.hash | select(startswith("sha256-"))')
echo "New source hash: $NEW_SRC_HASH"

# Update version and source hash. The sed is scoped to the `src` block so it
# cannot clobber the pnpmDeps hash, which uses the same `hash = ` key.
sed -i "s|version = \"$CURRENT_VERSION\"|version = \"$LATEST_VERSION\"|" default.nix
sed -i "/src = fetchFromGitHub/,/};/s|hash = \"sha256-[^\"]*\";|hash = \"$NEW_SRC_HASH\";|" default.nix

FAKE_HASH="sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="

# Build each dependency in isolation. A full build can fail on Cargo before
# fetching pnpm dependencies, and Cargo may report its mismatch on the nested
# vendor-staging derivation instead of the outer cargoDeps derivation.
rediscover_hash() {
    local attr="$1" output hash
    if output=$(nix-build "$REPO_ROOT" -A "$attr" --no-out-link 2>&1); then
        echo "ERROR: Expected a hash mismatch for $attr" >&2
        return 1
    fi

    hash=$(awk -v fake="$FAKE_HASH" '
        /hash mismatch in fixed-output derivation/ { expected = 0 }
        $1 == "specified:" { expected = ($2 == fake) }
        $1 == "got:" && expected && $2 ~ /^sha256-/ { print $2; exit }
    ' <<< "$output")
    if [ -z "$hash" ]; then
        echo "ERROR: Could not extract the dependency hash for $attr" >&2
        printf '%s\n' "$output" | tail -30 >&2
        return 1
    fi
    printf '%s\n' "$hash"
}

echo "Updating pnpmDeps hash..."
sed -i "/pnpmDeps = fetchPnpmDeps/,/};/s|hash = \"sha256-[^\"]*\";|hash = \"$FAKE_HASH\";|" default.nix
PNPM_HASH=$(rediscover_hash blink.pnpmDeps)
sed -i "/pnpmDeps = fetchPnpmDeps/,/};/s|hash = \"$FAKE_HASH\";|hash = \"$PNPM_HASH\";|" default.nix
echo "New pnpmDeps hash: $PNPM_HASH"

echo "Updating cargoHash..."
sed -i "s|cargoHash = \"sha256-[^\"]*\";|cargoHash = \"$FAKE_HASH\";|" default.nix
CARGO_HASH=$(rediscover_hash blink.cargoDeps)
sed -i "s|cargoHash = \"$FAKE_HASH\";|cargoHash = \"$CARGO_HASH\";|" default.nix
echo "New cargoHash: $CARGO_HASH"

# Verify the build works
echo "Verifying build..."
if nix-build "$REPO_ROOT" -A blink --no-out-link; then
    echo "Build successful!"
else
    echo "Build failed! Manual intervention may be required."
    exit 1
fi

echo "Updated to version $LATEST_VERSION"

# Commit changes
if command -v git &> /dev/null && [ -d "$REPO_ROOT/.git" ]; then
    git add default.nix
    git commit -m "blink: $CURRENT_VERSION -> $LATEST_VERSION" || true
fi
