#!/usr/bin/env bash

set -euo pipefail

## Update custom pkgs and flake inputs

# Use NIXOS_CONFIG_DIR if set (from Nix wrapper), otherwise resolve from script location
if [ -n "${NIXOS_CONFIG_DIR:-}" ]; then
    NIXOS_DIR="$NIXOS_CONFIG_DIR"
else
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    NIXOS_DIR="$(dirname "$SCRIPT_DIR")"
fi
PKGS_DIR="${NIXOS_DIR}/pkgs"

# Nothing here needs root; as root it would leave root-owned files in the repo.
drop_root_privileges() {
	local invoking_home
	invoking_home="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
	exec runuser -u "$SUDO_USER" -- env HOME="$invoking_home" "$0" "$@"
}

if [ "$(id -u)" -eq 0 ] && [ -n "${SUDO_USER:-}" ]; then
	drop_root_privileges "$@"
fi

# Print each command before running it, so the exact invocation stays on screen.
run_shown() {
	printf '$'
	printf ' %q' "$@"
	printf '\n'
	"$@"
}

usage() {
	echo "Usage: $0"
	echo ""
	echo "Update custom pkgs and flake inputs."
	echo ""
	echo "This script:"
	echo "  1. Runs update.sh for each custom package"
	echo "  2. Moves the mpv script pins forward and installs them (../mpv)"
	echo "  3. Runs nix flake update"
	exit 1
}

update_pkg() {
	local pkg_dir="$1"
	local pkg_name
	pkg_name="$(basename "$pkg_dir")"
	echo "⬆️  Updating ${pkg_name}..."
	if [ -f "${pkg_dir}/update.sh" ]; then
		(cd "$pkg_dir" && run_shown ./update.sh)
	else
		echo "⚠️  Warning: update.sh not found for ${pkg_name}, skipping"
	fi
}

echo -e "\n📦 Updating custom pkgs..."
for pkg_dir in "${PKGS_DIR}"/*/; do
    [ -f "${pkg_dir}/update.sh" ] && update_pkg "$pkg_dir"
done

echo -e "\n🎬 Updating mpv scripts..."
MPV_DIR="$(dirname "$NIXOS_DIR")/mpv"
if [ -x "${MPV_DIR}/update-scripts.sh" ]; then
	run_shown "${MPV_DIR}/update-scripts.sh"
	run_shown "${MPV_DIR}/install-scripts.sh"
else
	echo "⚠️  Warning: ${MPV_DIR}/update-scripts.sh not found, skipping"
fi

echo -e "\n🔄 Running nix flake update."
(cd "$NIXOS_DIR" && run_shown nix flake update)

echo -e "\n✅ Update completed successfully!"
