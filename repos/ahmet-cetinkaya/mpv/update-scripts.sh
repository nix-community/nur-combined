#!/usr/bin/env bash
# Moves the pins in scripts.lock to the newest upstream version and records the new SHA-256.
# It only edits scripts.lock. Run install-scripts.sh afterwards to install, and review
# `git diff scripts.lock` first: the new hashes prove the download is stable, not that upstream is safe.
# Needs git, curl and sha256sum.

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
lock_file="$script_dir/scripts.lock"
UOSC_REPOSITORY="https://github.com/tomasklaen/uosc"
THUMBFAST_REPOSITORY="https://github.com/po5/thumbfast"
SKIPSILENCE_REPOSITORY="https://codeberg.org/ferreum/mpv-skipsilence"
MEMO_REPOSITORY="https://github.com/po5/memo"
SMARTSKIP_REPOSITORY="https://github.com/Eisa01/mpv-scripts"

for required_tool in git curl sha256sum; do
  if ! command -v "$required_tool" >/dev/null 2>&1; then
    echo "Missing required tool: $required_tool" >&2
    exit 1
  fi
done

# shellcheck source=scripts.lock
source "$lock_file"

fail() {
  echo "$1" >&2
  exit 1
}

# Newest release tag that looks like MAJOR.MINOR.PATCH.
latest_release_tag() {
  git ls-remote --tags --refs "$1" | sed 's|.*refs/tags/||' | { grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' || true; } | sort -V | tail -n 1
}

latest_head_commit() {
  git ls-remote "$1" HEAD | cut -f1
}

set_lock_value() {
  sed -i "s|^$1=.*|$1=\"$2\"|" "$lock_file"
  # shellcheck source=scripts.lock
  source "$lock_file"
}

# Moves one pin to $5. $1 is a display name, $2-$4 name the lock variables for its version, hash and URL.
update_component() {
  local label="$1" version_var="$2" sha_var="$3" url_var="$4" latest="$5"
  local current="${!version_var}" new_sha

  [ -n "$latest" ] || fail "$label: could not read the latest version from upstream"
  if [ "$current" = "$latest" ]; then
    echo "$label: up to date (${current:0:12})"
    return
  fi

  set_lock_value "$version_var" "$latest"
  if ! new_sha="$(curl -fsSL --max-time 120 "${!url_var}" | sha256sum | cut -d' ' -f1)"; then
    set_lock_value "$version_var" "$current"
    fail "$label: download failed for ${!url_var}"
  fi
  set_lock_value "$sha_var" "$new_sha"
  echo "$label: ${current:0:12} -> ${latest:0:12}"
}

update_component "uosc" UOSC_VERSION UOSC_SHA256 UOSC_URL "$(latest_release_tag "$UOSC_REPOSITORY")"
update_component "thumbfast" THUMBFAST_COMMIT THUMBFAST_SHA256 THUMBFAST_URL "$(latest_head_commit "$THUMBFAST_REPOSITORY")"
update_component "skipsilence" SKIPSILENCE_COMMIT SKIPSILENCE_SHA256 SKIPSILENCE_URL "$(latest_head_commit "$SKIPSILENCE_REPOSITORY")"
update_component "memo" MEMO_COMMIT MEMO_SHA256 MEMO_URL "$(latest_head_commit "$MEMO_REPOSITORY")"
update_component "SmartSkip" SMARTSKIP_COMMIT SMARTSKIP_SHA256 SMARTSKIP_URL "$(latest_head_commit "$SMARTSKIP_REPOSITORY")"
