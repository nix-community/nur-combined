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

failed=()

# Run one step and record its name when it fails, so one broken upstream does
# not stop the remaining updates.
run_step() {
	local name="$1"
	shift
	if ! "$@"; then
		echo "❌ ${name} failed"
		failed+=("$name")
	fi
}

update_pkg() {
	local pkg_dir="$1"
	echo "⬆️  Updating $(basename "$pkg_dir")..."
	(cd "$pkg_dir" && run_shown bash ./update.sh)
}

flake_update() {
	(cd "$NIXOS_DIR" && run_shown nix flake update)
}

echo -e "\n📦 Updating custom pkgs..."
for update_script in "${PKGS_DIR}"/*/update.sh; do
	pkg_dir="$(dirname "$update_script")"
	run_step "$(basename "$pkg_dir")" update_pkg "$pkg_dir"
done

echo -e "\n🎬 Updating mpv scripts..."
MPV_DIR="$(dirname "$NIXOS_DIR")/mpv"
if [ -x "${MPV_DIR}/update-scripts.sh" ]; then
	run_step "mpv scripts" run_shown "${MPV_DIR}/update-scripts.sh"
	run_step "mpv install" run_shown "${MPV_DIR}/install-scripts.sh"
else
	echo "⚠️  Warning: ${MPV_DIR}/update-scripts.sh not found, skipping"
fi

echo -e "\n🔄 Running nix flake update."
run_step "nix flake update" flake_update

if [ "${#failed[@]}" -gt 0 ]; then
	echo -e "\n❌ Update finished with failures: ${failed[*]}"
	exit 1
fi

echo -e "\n✅ Update completed successfully!"
