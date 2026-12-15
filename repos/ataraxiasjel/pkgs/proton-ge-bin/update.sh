attr="${UPDATE_NIX_ATTR_PATH:?run this through maintainers/scripts/update.nix}"
oldVersion="${UPDATE_NIX_OLD_VERSION:?run this through maintainers/scripts/update.nix}"

version="$(curl -fsSL "https://api.github.com/repos/GloriousEggroll/proton-ge-custom/releases" \
  | jq -er 'map(select(.prerelease == false)) | .[0].tag_name')"

if [[ -z "$version" || "$version" == null ]]; then
  echo "$attr: could not determine the latest version" >&2
  exit 1
fi
if [[ "$version" == "$oldVersion" ]]; then
  echo "$attr: already at the latest version $version" >&2
  exit 0
fi

update-source-version "pkgsCross.gnu64.$attr" "$version" \
  --ignore-same-version --ignore-same-hash

# nix-build refuses to build foreign fixed-output derivations, so
# update-source-version cannot hash the aarch64 tarball on an x86_64 runner.
# Prefetch it natively; --unpack produces fetchzip's hash and --name matches
# the store path fetchzip expects.
url="$(nix-instantiate --eval --strict --raw -E "with (import ./. {}); pkgsCross.aarch64-multiplatform.$attr.src.url")"
hash="$(nix store prefetch-file --unpack --name source --json "$url" | jq --raw-output .hash)"
update-source-version "pkgsCross.aarch64-multiplatform.$attr" "$version" "$hash" \
  --ignore-same-version --ignore-same-hash
