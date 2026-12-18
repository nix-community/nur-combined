#!/usr/bin/env bash
# Installs the mpv scripts this config uses, pinned by version and SHA-256.
# Works on any Linux distribution. Needs curl, unzip and sha256sum.
# Usage: ./install-scripts.sh   (target: $MPV_CONFIG_DIR, default ~/.config/mpv)

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Pinned versions, hashes and URLs. update-scripts.sh moves these pins forward.
# shellcheck source=scripts.lock
source "$script_dir/scripts.lock"

config_dir="${MPV_CONFIG_DIR:-$HOME/.config/mpv}"

for required_tool in curl unzip sha256sum; do
  if ! command -v "$required_tool" >/dev/null 2>&1; then
    echo "Missing required tool: $required_tool" >&2
    exit 1
  fi
done

work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT

# Downloads $1 to $3 and refuses to continue unless its SHA-256 equals $2.
download_verified() {
  local url="$1" expected_sha256="$2" destination="$3" actual_sha256
  curl -fsSL --max-time 120 -o "$destination" "$url"
  actual_sha256="$(sha256sum "$destination" | cut -d' ' -f1)"
  if [ "$actual_sha256" != "$expected_sha256" ]; then
    echo "Checksum mismatch for $url" >&2
    echo "  expected: $expected_sha256" >&2
    echo "  actual:   $actual_sha256" >&2
    exit 1
  fi
}

# memo writes its history here (script-opts/memo.conf) and mpv does not create the directory.
mkdir -p "$config_dir/scripts" "$config_dir/fonts" "${XDG_STATE_HOME:-$HOME/.local/state}/mpv"

echo "Installing uosc $UOSC_VERSION..."
download_verified "$UOSC_URL" "$UOSC_SHA256" "$work_dir/uosc.zip"
unzip -q "$work_dir/uosc.zip" -d "$work_dir/uosc"
rm -rf "$config_dir/scripts/uosc"
cp -r "$work_dir/uosc/scripts/uosc" "$config_dir/scripts/uosc"
cp "$work_dir"/uosc/fonts/* "$config_dir/fonts/"
chmod +x "$config_dir/scripts/uosc/bin/ziggy-linux"

echo "Installing thumbfast ${THUMBFAST_COMMIT:0:7}..."
download_verified "$THUMBFAST_URL" "$THUMBFAST_SHA256" "$config_dir/scripts/thumbfast.lua"

echo "Installing skipsilence ${SKIPSILENCE_COMMIT:0:7}..."
download_verified "$SKIPSILENCE_URL" "$SKIPSILENCE_SHA256" "$config_dir/scripts/skipsilence.lua"

echo "Installing memo ${MEMO_COMMIT:0:7}..."
download_verified "$MEMO_URL" "$MEMO_SHA256" "$config_dir/scripts/memo.lua"

echo "Installing SmartSkip ${SMARTSKIP_COMMIT:0:7}..."
download_verified "$SMARTSKIP_URL" "$SMARTSKIP_SHA256" "$config_dir/scripts/SmartSkip.lua"

echo "Done. Scripts installed in $config_dir"
