attr="${UPDATE_NIX_ATTR_PATH:?run this through maintainers/scripts/update.nix}"
oldVersion="${UPDATE_NIX_OLD_VERSION:?run this through maintainers/scripts/update.nix}"

version="$(curl -fsSL "https://api.github.com/repos/lexiforest/curl-impersonate/releases/latest" \
  | jq -er '.tag_name | ltrimstr("v")')"

if [[ -z "$version" || "$version" == null ]]; then
  echo "$attr: could not determine the latest version" >&2
  exit 1
fi
if [[ "$version" == "$oldVersion" ]]; then
  echo "$attr: already at the latest version $version" >&2
  exit 0
fi

# src is chosen per system, and update-source-version only patches the hash of
# the package set it evaluates, so update both architectures. --ignore-same-version
# keeps the second run from bailing out after the first one bumped the version.
update-source-version "pkgsCross.gnu64.curl-impersonate-bin" "$version" --ignore-same-version
update-source-version "pkgsCross.aarch64-multiplatform.curl-impersonate-bin" "$version" --ignore-same-version
