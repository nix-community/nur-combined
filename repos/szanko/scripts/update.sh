#!/usr/bin/env bash
# Update the packages of this NUR repository to their latest upstream version.
#
# Every package exposed under `packages.<system>` in the flake is updated with
# nix-update. Packages whose version contains "unstable" follow the newest
# commit of the default branch; all others follow the newest release/tag.
# A few packages that nix-update cannot handle on its own have custom hooks
# below.
#
# Usage: scripts/update.sh [options] [attr...]
#
#   -c, --commit      commit every successful update separately
#   -b, --build       build each package after updating it
#   -i, --inputs      also run `nix flake update` (committed with --commit)
#   -s, --system SYS  system to evaluate packages for (default: current)
#   -l, --list        list the packages and how they would be updated, then exit
#   -n, --dry-run     print the commands instead of running them
#   -h, --help        show this help
#
# Without attribute names all packages are updated. Failures do not stop the
# run; a summary is printed at the end and the exit code is non-zero if any
# package failed.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

# Libraries leaking in from the calling environment (e.g. a desktop session)
# can break the Python interpreter nix-update runs on.
unset LD_LIBRARY_PATH LD_PRELOAD

# --------------------------------------------------------------------------
# Per-package configuration
# --------------------------------------------------------------------------

# Packages that are never updated automatically.
SKIP=(
)

# Extra nix-update arguments per package (appended after the defaults).
declare -A EXTRA_ARGS=(
  # Versioned by date but pinned to a commit: follow the default branch.
  [bsa-browser-cli]="--version=branch"
)

# Packages handled entirely by a custom function `update_<attr>` (with `-`
# and `.` replaced by `_`). They get the attribute name as first argument.
CUSTOM=(
  deflix-stremio
  knime
)

# Functions run after a successful nix-update: `post_<attr>`.
POST=(
  anisette-v3-server
)

# --------------------------------------------------------------------------
# Option parsing
# --------------------------------------------------------------------------

COMMIT=0
BUILD=0
INPUTS=0
LIST=0
DRY_RUN=0
SYSTEM=""
ATTRS=()

usage() { sed -n '2,/^$/{s/^# \{0,1\}//;p}' "${BASH_SOURCE[0]}"; }

while (($#)); do
  case "$1" in
    -c|--commit) COMMIT=1 ;;
    -b|--build) BUILD=1 ;;
    -i|--inputs) INPUTS=1 ;;
    -l|--list) LIST=1 ;;
    -n|--dry-run) DRY_RUN=1 ;;
    -s|--system) SYSTEM="${2:?--system needs an argument}"; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "unknown option: $1" >&2; usage >&2; exit 2 ;;
    *) ATTRS+=("$1") ;;
  esac
  shift
done

if [[ -z "$SYSTEM" ]]; then
  SYSTEM="$(nix eval --impure --raw --expr builtins.currentSystem)"
fi

# --------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*" >&2; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }
err()  { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; }

run() {
  if ((DRY_RUN)); then
    printf '+ %q' "$1"; shift; printf ' %q' "$@"; printf '\n'
  else
    "$@"
  fi
}

contains() {
  local needle="$1"; shift
  local x
  for x in "$@"; do [[ "$x" == "$needle" ]] && return 0; done
  return 1
}

fn_name() { local s="${2//-/_}"; printf '%s_%s' "$1" "${s//./_}"; }

# Run nix-update from PATH, or from the flake's nixpkgs if it is not installed.
nix_update() {
  if command -v nix-update >/dev/null; then
    run nix-update "$@"
  else
    run nix shell --inputs-from "$ROOT" nixpkgs#nix-update -c nix-update "$@"
  fi
}

pkg_eval() { nix eval --raw ".#packages.${SYSTEM}.$1.$2" 2>/dev/null; }

# File defining a package, relative to the repository root. `meta.position`
# points into the flake's copy in the store, so strip that prefix.
pkg_file() {
  nix eval --raw ".#packages.${SYSTEM}.$1.meta.position" 2>/dev/null \
    | sed -E 's/:[0-9]+$//; s|^/nix/store/[^/]+/||; s|^'"$ROOT"'/||'
}

# Hash of a fetcher result, computed by letting a fixed-output derivation fail.
# Usage: prefetch_hash '<nix expression with pkgs in scope, hash = "">'
prefetch_hash() {
  local expr="$1" out
  out="$(nix build --no-link --impure --expr "
    let pkgs = import (builtins.getFlake \"$ROOT\").inputs.nixpkgs { };
    in with pkgs; $expr" 2>&1)" && { err "expected a hash mismatch for: $expr"; return 1; }
  sed -n 's/^[[:space:]]*got:[[:space:]]*\(sha256-[A-Za-z0-9+/=]*\).*/\1/p' <<<"$out" | tail -n1 | grep . \
    || { err "could not determine hash:"; echo "$out" >&2; return 1; }
}

# Newest semver-like tag of a git repository (leading "v" stripped).
latest_git_tag() {
  git ls-remote --tags --refs "$1" \
    | sed 's|.*refs/tags/||; s/^v//' \
    | grep -E '^[0-9]+(\.[0-9]+)*$' \
    | sort -V | tail -n1
}

commit_pkg() {
  local attr="$1" old="$2" new="$3" file
  ((COMMIT)) || return 0
  [[ "$old" == "$new" ]] && return 0
  file="$(dirname "$(pkg_file "$attr")")"
  run git add -- "$file"
  run git commit -q -m "$attr: $old -> $new" -- "$file"
}

# --------------------------------------------------------------------------
# Custom updaters
# --------------------------------------------------------------------------

# Prebuilt release assets for several platforms, each with its own hash.
update_deflix_stremio() {
  local attr="$1" file old new sys url hash
  file="$(pkg_file "$attr")"
  old="$(pkg_eval "$attr" version)"
  new="$(latest_git_tag https://github.com/doingodswork/deflix-stremio.git)"
  [[ -n "$new" ]] || { err "$attr: no release tag found"; return 1; }
  if [[ "$old" == "$new" ]]; then log "$attr is up to date ($old)"; return 0; fi
  log "$attr: $old -> $new"

  declare -A asset=(
    [x86_64-linux]="Linux_x64.tar.gz"
    [x86_64-darwin]="macOS_x64.tar.gz"
    [x86_64-windows]="Windows_x64.zip"
  )
  for sys in "${!asset[@]}"; do
    url="https://github.com/doingodswork/deflix-stremio/releases/download/v${new}/deflix-stremio_v${new}_${asset[$sys]}"
    if ((DRY_RUN)); then echo "+ prefetch $url"; continue; fi
    hash="$(prefetch_hash "fetchzip { url = \"$url\"; hash = \"\"; stripRoot = false; }")" || return 1
    sed -i "s|\(\"$sys\"[[:space:]]*=[[:space:]]*\"\)sha256-[^\"]*\"|\1$hash\"|" "$file"
  done
  run sed -i "s|^\([[:space:]]*version[[:space:]]*=[[:space:]]*\"\)[^\"]*\"|\1$new\"|" "$file"
  commit_pkg "$attr" "$old" "$new"
}

# Not a git source: the "latest" download redirects to the newest release.
update_knime() {
  local attr="$1" old new
  old="$(pkg_eval "$attr" version)"
  new="$(curl -fsSIL -o /dev/null -w '%{url_effective}' \
      https://download.knime.org/analytics-platform/linux/knime-latest-linux.gtk.x86_64.tar.gz \
    | sed -n 's/.*knime_\([0-9.]*\)\.linux.*/\1/p')"
  [[ -n "$new" ]] || { err "$attr: could not determine latest version"; return 1; }
  if [[ "$old" == "$new" ]]; then log "$attr is up to date ($old)"; return 0; fi
  update_with_nix_update "$attr" "--version=$new"
}

# dub-lock.json must be regenerated from the new source.
post_anisette_v3_server() {
  local attr="$1" src dir
  dir="$(dirname "$(pkg_file "$attr")")"
  if ((DRY_RUN)); then echo "+ regenerate $dir/dub-lock.json"; return 0; fi
  src="$(nix build --no-link --print-out-paths ".#packages.${SYSTEM}.${attr}.src")" || return 1
  if ! (cd "$src" && nix shell --inputs-from "$ROOT" nixpkgs#dub-to-nix -c dub-to-nix) > "$dir/dub-lock.json.new"; then
    rm -f "$dir/dub-lock.json.new"
    return 1
  fi
  mv "$dir/dub-lock.json.new" "$dir/dub-lock.json"
}

# --------------------------------------------------------------------------
# Generic updater
# --------------------------------------------------------------------------

update_with_nix_update() {
  local attr="$1"; shift
  local old new args=(--flake --system "$SYSTEM")
  old="$(pkg_eval "$attr" version)"

  if [[ "$old" == *unstable* ]]; then
    args+=(--version=branch)
  fi
  ((BUILD)) && args+=(--build)
  # shellcheck disable=SC2206
  [[ -n "${EXTRA_ARGS[$attr]:-}" ]] && args+=(${EXTRA_ARGS[$attr]})
  args+=("$@")

  log "updating $attr ($old)"
  nix_update "${args[@]}" "$attr" || return 1

  if contains "$attr" "${POST[@]}"; then
    "$(fn_name post "$attr")" "$attr" || return 1
  fi

  ((DRY_RUN)) && return 0
  new="$(pkg_eval "$attr" version)"
  if [[ "$old" == "$new" ]] && git diff --quiet -- "$(dirname "$(pkg_file "$attr")")"; then
    log "$attr is up to date ($old)"
  else
    log "$attr: $old -> $new"
    commit_pkg "$attr" "$old" "$new"
  fi
}

update_one() {
  local attr="$1"
  if ! contains "$attr" "${CUSTOM[@]}"; then
    update_with_nix_update "$attr"
    return
  fi
  "$(fn_name update "$attr")" "$attr" || return 1
  # nix-update builds on its own with --build; custom updaters do not.
  if ((BUILD)) && ! ((DRY_RUN)); then
    nix build --no-link ".#packages.${SYSTEM}.${attr}" || return 1
  fi
}

# --------------------------------------------------------------------------
# Main
# --------------------------------------------------------------------------

if ((COMMIT)) && ! ((DRY_RUN)) && ! git diff --quiet HEAD --; then
  err "working tree has uncommitted changes; commit or stash them before using --commit"
  exit 1
fi

if ((${#ATTRS[@]} == 0)); then
  mapfile -t ATTRS < <(nix eval --json ".#packages.${SYSTEM}" --apply builtins.attrNames | jq -r '.[]')
fi

if ((LIST)); then
  for attr in "${ATTRS[@]}"; do
    version="$(pkg_eval "$attr" version || echo '?')"
    if contains "$attr" "${SKIP[@]}"; then how="skipped"
    elif contains "$attr" "${CUSTOM[@]}"; then how="custom"
    elif [[ "$version" == *unstable* || "${EXTRA_ARGS[$attr]:-}" == *branch* ]]; then how="latest commit"
    else how="latest release"; fi
    printf '%-28s %-32s %s\n' "$attr" "$version" "$how"
  done
  exit 0
fi

if ((INPUTS)); then
  log "updating flake inputs"
  run nix flake update
  if ((COMMIT)) && ! git diff --quiet -- flake.lock; then
    run git commit -q -m "flake.lock: update" -- flake.lock
  fi
fi

failed=()
for attr in "${ATTRS[@]}"; do
  if contains "$attr" "${SKIP[@]}"; then
    log "skipping $attr"
    continue
  fi
  if ! update_one "$attr"; then
    err "failed to update $attr"
    failed+=("$attr")
    # Do not leave half-done changes behind when committing per package.
    if ((COMMIT)) && ! ((DRY_RUN)); then
      dir="$(dirname "$(pkg_file "$attr")")"
      [[ -n "$dir" && "$dir" != . ]] && git checkout -q -- "$dir" 2>/dev/null
    fi
  fi
done

if ((${#failed[@]})); then
  err "failed: ${failed[*]}"
  exit 1
fi
log "done"
