#!/usr/bin/env bash

set -euo pipefail

## Apply NixOS flake configuration for a given host

# Use NIXOS_CONFIG_DIR if set (from Nix wrapper), otherwise resolve from script location
if [ -n "${NIXOS_CONFIG_DIR:-}" ]; then
    NIXOS_DIR="$NIXOS_CONFIG_DIR"
else
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    NIXOS_DIR="$(dirname "$SCRIPT_DIR")"
fi

# Print each command before running it, so the exact invocation stays on screen.
run_shown() {
	printf '$'
	printf ' %q' "$@"
	printf '\n'
	"$@"
}

# Function to display usage
usage() {
	echo "Usage: $0 <host>"
	echo ""
	echo "Apply NixOS flake configuration for the specified host."
	echo ""
	echo "Examples:"
	echo "  $0 karakiz"
	echo "  $0 myhost"
	exit 1
}

# Check if exactly one non-empty host argument is provided
if [[ $# -ne 1 || -z "$1" ]]; then
	echo "Error: Exactly one host argument is required."
	echo ""
	usage
fi

HOST="$1"

echo "🔧 Applying NixOS flake for ${HOST}..."

# A host's extra binary caches only reach the Nix daemon after its first switch,
# so pass them on the command line too. They are read from the host's own
# config, so this list cannot drift from it. The output is two plain-text
# lines (caches, then their keys) because akana has no JSON tooling.
cache_settings=$(nix eval --impure --raw "$NIXOS_DIR#nixosConfigurations.$HOST.config.nix.settings" \
	--apply 's: builtins.concatStringsSep " " (s.extra-substituters or []) + "\n" + builtins.concatStringsSep " " (s.extra-trusted-public-keys or [])')
extra_substituters=${cache_settings%%$'\n'*}
extra_trusted_keys=${cache_settings#*$'\n'}

cache_options=()
if [ -n "$extra_substituters" ]; then
	cache_options=(
		--option extra-substituters "$extra_substituters"
		--option extra-trusted-public-keys "$extra_trusted_keys"
	)
fi

# --impure: modules/apps/work/insurup.nix loads a gitignored, machine-local
# module by absolute path, which pure flake evaluation forbids.
run_shown sudo nixos-rebuild switch \
	--impure \
	"${cache_options[@]}" \
	--flake "$NIXOS_DIR#$HOST"

echo "✨ NixOS flake applied successfully!"
