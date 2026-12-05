#!/usr/bin/env bash
# shellcheck shell=bash
# Print the store path of a package's `src`, or nothing when it has no evaluable source.
# A fixed-output source changes path exactly when its content hash changes, so this
# identifies a new upstream revision even when the version string stays the same
# (e.g. two commits on one day of a `0-unstable-<date>` package).
set -euo pipefail

flake=${1:?flake is required}
package=${2:?package is required}
if [[ ! "$package" =~ ^[a-z][a-z0-9_-]{0,63}$ ]]; then
  echo "Invalid package attribute: $package" >&2
  exit 2
fi

if source=$(nix eval --raw "$flake#$package.src.outPath" 2>/dev/null) \
  && [[ "$source" =~ ^/nix/store/[0-9a-z]{32}-[^/[:space:]]+$ ]]; then
  printf '%s' "$source"
fi
