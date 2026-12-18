#!/usr/bin/env bash

set -euo pipefail

# Print each command before running it, so the exact invocation stays on screen.
run_shown() {
	printf '$'
	printf ' %q' "$@"
	printf '\n'
	"$@"
}

echo "🧹 Starting Nix cleanup..."

echo "🗑️  Collecting user garbage..."
run_shown nix-collect-garbage -d

echo "🖥️  Collecting system garbage..."
run_shown sudo nix-collect-garbage -d

echo "⚡ Optimising the Nix store (this may take a while)..."
run_shown nix-store --optimise

echo "✅ Cleanup complete!"
