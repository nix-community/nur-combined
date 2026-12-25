#!/usr/bin/env nix-shell
#!nix-shell -i bash --pure --keep GITHUB_TOKEN --keep FORCE_UPDATE -p bash coreutils gnused gawk curl jq yq-go python3 nix git gnutar cacert
# Path B updater for pkgs/fushi; update-nix.py runs it with cwd = pkgs/fushi/.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HELPER="$SCRIPT_DIR/update-helper.py"
DEFAULT_NIX="$SCRIPT_DIR/default.nix"
GIT_HASHES="$SCRIPT_DIR/git-hashes.json"
SRI_SCRIPT="$SCRIPT_DIR/../../.github/script/fetch-sri-hash.sh"
TAG_SCRIPT="$SCRIPT_DIR/../../.github/script/github-tag-fetch.sh"
UPSTREAM="hajisensai/Fushi"

info() { printf '[fushi-update] %s\n' "$*"; }
die() {
  printf '[fushi-update] error: %s\n' "$*" >&2; exit 1
}

# --- Infrastructure ---------------------------------------------------------

download() {
  local url="$1" output="$2"
  curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 --retry-connrefused \
    "$url" -o "$output" || die "download failed: $url"
}

sri_hash() {
  local url="$1"
  shift
  local attempt
  for attempt in 1 2 3; do
    if bash "$SRI_SCRIPT" "$url" "$@" 2>/dev/null; then
      return 0
    fi
    sleep 2
  done
  die "hash fetch failed: $url"
}

helper() { python3 "$HELPER" "$@"; }

# --- Phases -----------------------------------------------------------------

sync_release() {
  local tag="$1" version="$2" src_sri license_sri terms_sri lock_sri
  src_sri="$(sri_hash "https://github.com/${UPSTREAM}/archive/refs/tags/${tag}.tar.gz" --unpack)"
  license_sri="$(sri_hash "https://raw.githubusercontent.com/${UPSTREAM}/${tag}/LICENSE")"
  terms_sri="$(sri_hash "https://raw.githubusercontent.com/${UPSTREAM}/${tag}/ADDITIONAL_TERMS.md")"
  lock_sri="$(sri_hash "https://raw.githubusercontent.com/${UPSTREAM}/${tag}/pubspec.lock")"
  helper release "$DEFAULT_NIX" "$version" "$src_sri" "$license_sri" "$terms_sri" "$lock_sri"
}

sync_cargo_locks() {
  local crate
  for crate in fushi_compute fushi_fsrs fushi_web_core fushi_rwkv fushi_music fushi_corpus; do
    cp "$WORK/native/$crate/Cargo.lock" "$SCRIPT_DIR/Cargo.$crate.lock"
  done
}

sync_pub_git() {
  local lock_json="$1" git_url archive_url sri
  helper git-url "$lock_json" "$GIT_HASHES" "$WORK/git-url.txt"
  archive_url="$(cat "$WORK/git-url.txt")"
  sri="$(sri_hash "$archive_url" --unpack)"
  helper git-hashes "$GIT_HASHES" "$sri"
}

sync_webrtc() {
  local lock_json="$1" pub_version binary_version x64_sri arm64_sri
  pub_version="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["packages"]["flutter_webrtc"]["version"])' "$lock_json")"
  download "https://raw.githubusercontent.com/flutter-webrtc/flutter-webrtc/refs/tags/v${pub_version}/third_party/libwebrtc_version.ini" \
    "$WORK/webrtc.ini"
  binary_version="$(yq -p ini -o json '.libwebrtc.binary_version' "$WORK/webrtc.ini" | tr -d '"')"
  [ -n "$binary_version" ] || die "empty libwebrtc.binary_version"
  x64_sri="$(sri_hash "https://github.com/webrtc-sdk/libwebrtc/releases/download/${binary_version}/libwebrtc-linux-x64-release.zip" --unpack)"
  arm64_sri="$(sri_hash "https://github.com/webrtc-sdk/libwebrtc/releases/download/${binary_version}/libwebrtc-linux-arm64-release.zip" --unpack)"
  helper webrtc-version "$DEFAULT_NIX" "$binary_version"
  helper webrtc-hashes "$DEFAULT_NIX" "$x64_sri" "$arm64_sri"
}

sync_cargo_git() {
  local cargo_lock="$1" revs rav1d_rev cue_rev rav1d_sri cue_sri
  revs="$(python3 "$HELPER" cargo-revs "$cargo_lock")"
  rav1d_rev="$(printf '%s\n' "$revs" | sed -n '1p')"
  cue_rev="$(printf '%s\n' "$revs" | sed -n '2p')"
  [ -n "$rav1d_rev" ] && [ -n "$cue_rev" ] || die "missing git revs in fushi_compute/Cargo.lock"
  rav1d_sri="$(sri_hash "https://github.com/hajisensai/rav1d/archive/${rav1d_rev}.tar.gz" --unpack)"
  cue_sri="$(sri_hash "https://github.com/hajisensai/fushi-subtitles/archive/${cue_rev}.tar.gz" --unpack)"
  helper cargo-hashes "$DEFAULT_NIX" "$rav1d_sri" "$cue_sri"
}

sync_patch_overlays() {
  helper patch-overlays "$DEFAULT_NIX" "$WORK/ci/patches/hosted" "$WORK/pubspec.lock.json"
}

# --- Main -------------------------------------------------------------------

info "resolving latest release"
raw_tag="$(bash "$TAG_SCRIPT" "$UPSTREAM")"
new_version="${raw_tag#v}"
old_version="$(helper version "$DEFAULT_NIX")"
[ -n "$new_version" ] || die "could not determine latest version"
if [ "$new_version" = "$old_version" ] && [ "${FORCE_UPDATE:-}" != "true" ]; then
  info "already at $new_version"
  exit 0
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

info "fetching release $raw_tag"
download "https://github.com/${UPSTREAM}/archive/refs/tags/${raw_tag}.tar.gz" "$WORK/src.tar.gz"
tar -xzf "$WORK/src.tar.gz" -C "$WORK" --strip-components=1 2>/dev/null
yq -o=json "." "$WORK/pubspec.lock" >"$WORK/pubspec.lock.json"

info "updating $old_version -> $new_version"
sync_release "$raw_tag" "$new_version"
sync_cargo_locks
sync_pub_git "$WORK/pubspec.lock.json"
sync_webrtc "$WORK/pubspec.lock.json"
sync_cargo_git "$WORK/native/fushi_compute/Cargo.lock"
sync_patch_overlays

info "verifying evaluation"
nix eval --raw ".#legacyPackages.x86_64-linux.fushi.drvPath" >/dev/null 2>&1 \
  || die "evaluation failed for fushi-nix $new_version"
info "updated fushi-nix to $new_version"
