#!/usr/bin/env bash

# shamelessly stolen from the following MIT licensed repository:
# https://github.com/selfuryon/nix-update-action/tree/21ef9ccb47eb482821e0502a80e988e0dfe49e6b

set -euo pipefail

determinePackages() {
  # determine packages to update
  PACKAGES=$(nix flake show --json | jq -r '[.packages[] | keys[]] | sort | unique |  join(",")')
}

updatePackages() {
  # update packages
  for PACKAGE in ${PACKAGES//,/ }; do
    echo "Updating package '$PACKAGE'."
    args=()
    # Packages without (recent enough) releases follow their default branch
    if [[ "$(nix eval --raw ".#$PACKAGE.version")" == *-unstable-* ]]; then
      args+=(--version=branch)
    fi
    nix-update --flake "$PACKAGE" "${args[@]}" 1>/dev/null
  done
}

determinePackages
updatePackages
