#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REV="$(sed -n 's/.*rev = "\([^"]*\)".*/\1/p' "$DIR/source.nix")"

if [[ -z "$REV" ]]; then
  echo "Could not read rev from $DIR/source.nix" >&2
  exit 1
fi

mkdir -p "$DIR/manifests/engine" "$DIR/manifests/runtime"

fetch() {
  local src="$1"
  local dst="$2"
  curl -fsSL "https://raw.githubusercontent.com/PapilotAI/papilot/${REV}/${src}" -o "$DIR/manifests/${dst}"
}

fetch "package.json" "package.json"
fetch "package-lock.json" "package-lock.json"
fetch "engine/package.json" "engine/package.json"
fetch "engine/package-lock.json" "engine/package-lock.json"
fetch "nix/runtime/package.json" "runtime/package.json"
fetch "nix/runtime/package-lock.json" "runtime/package-lock.json"

echo "Synced Papilot manifests for rev $REV"
