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

# Rewrite the boot entries so the menu no longer lists generations whose files
# were just deleted. auto-optimise-store already deduplicates every new path.
echo "🥾 Rewriting boot entries..."
run_shown sudo /nix/var/nix/profiles/system/bin/switch-to-configuration boot

echo "✅ Cleanup complete!"
