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

# --impure: modules/apps/work/insurup.nix loads a gitignored, machine-local
# module by absolute path, which pure flake evaluation forbids.
run_shown sudo nixos-rebuild switch \
	--impure \
	--option extra-substituters "https://cache.nixos-cuda.org https://cache.lantian.pub/lantian" \
	--option extra-trusted-public-keys "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M= lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=" \
	--flake "$NIXOS_DIR#$HOST"

echo "✨ NixOS flake applied successfully!"
