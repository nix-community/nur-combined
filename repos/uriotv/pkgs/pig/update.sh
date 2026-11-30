#!/usr/bin/env bash
set -euo pipefail

# PiG builds through the recipe upstream keeps in its own repository
# (nix/package.nix), so the version lives in the fetched source and nix-update
# cannot move the pin: it reads version/hash out of this package's expression.
# This updater rewrites the two lines it owns.
pkg_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
nix_file="$pkg_dir/default.nix"
upstream="MichaelKinsy/PiG"

for command in curl python3 nix perl; do
  command -v "$command" >/dev/null || { echo "Required command not found: $command" >&2; exit 1; }
done

curl_args=(--fail --silent --show-error --location --retry 3
  --header 'Accept: application/vnd.github+json')
if [[ -n "${GITHUB_TOKEN:-}" ]]; then
  curl_args+=(--header "Authorization: Bearer ${GITHUB_TOKEN}")
fi

# Upstream also publishes a rolling `nightly` prerelease; select the newest
# stable vX.Y.Z explicitly instead of taking the first tag we see.
version="$(curl "${curl_args[@]}" \
  "https://api.github.com/repos/${upstream}/releases?per_page=100" \
  | python3 -B "$pkg_dir/latest-release.py")"

current="$(sed -n 's/^  version = "\(.*\)";$/\1/p' "$nix_file")"
[[ -n "$current" ]] || { echo "Cannot read the pinned pig version from $nix_file" >&2; exit 1; }

if [[ "$version" == "$current" ]]; then
  echo "pig is up to date ($current)"
  exit 0
fi
if ! python3 -c 'import sys; sys.exit(0 if tuple(map(int, sys.argv[1].split("."))) > tuple(map(int, sys.argv[2].split("."))) else 1)' \
  "$version" "$current"; then
  echo "pig: upstream release $version is not newer than $current; not downgrading" >&2
  exit 1
fi

# fetchFromGitHub wants the hash of the unpacked tree, which is what --unpack
# reports; a plain file hash would not match.
url="https://github.com/${upstream}/archive/v${version}.tar.gz"
hash="$(nix store prefetch-file --unpack --json "$url" \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["hash"])')"
if [[ ! "$hash" =~ ^sha256-[A-Za-z0-9+/]{43}=$ ]]; then
  echo "pig: unexpected source hash: $hash" >&2
  exit 1
fi

perl -0pi -e 's/(\n  version = ")[^"]+(";)/${1}'"$version"'${2}/' "$nix_file"
perl -0pi -e 's/(\n    hash = ")[^"]+(";)/${1}'"$hash"'${2}/' "$nix_file"

echo "Updated pig to $version"
