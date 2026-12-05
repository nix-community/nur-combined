#!/usr/bin/env bash
# shellcheck shell=bash
set -euo pipefail

package=${1:?package is required}
old_version=${2:?old version is required}
new_version_file=${3:?new version output file is required}
# advanced: a higher version, or the same version built from a new source (`revised`).
# unchanged: exactly the baseline version.
version_policy=${4:-advanced}
# Baseline `package_source.sh` output; empty disables source-revision detection.
old_source=${5-}

if [[ "$version_policy" != "advanced" && "$version_policy" != "unchanged" ]]; then
  echo "Invalid package version policy: $version_policy" >&2
  exit 2
fi

if [[ ! "$package" =~ ^[a-z][a-z0-9_-]{0,63}$ ]]; then
  echo "Invalid package attribute: $package" >&2
  exit 2
fi
if [[ ! "$old_version" =~ ^[0-9A-Za-z][0-9A-Za-z._+~-]{0,127}$ ]]; then
  echo "Invalid old package version: $old_version" >&2
  exit 2
fi

package_path="pkgs/$package"
.github/scripts/validate_package_source.sh "$package_path"
git add -A -- "$package_path"
if git diff --cached --quiet HEAD -- "$package_path"; then
  echo "Package candidate has no changes: $package" >&2
  exit 1
fi
before=$(git diff --cached --binary --full-index HEAD -- "$package_path" | sha256sum)

.github/scripts/run_updater.sh "$package"

outside=$(git status --porcelain --untracked-files=all -- . ":(exclude)$package_path/**")
if [[ -n "$outside" ]]; then
  echo "Updater changed files outside $package_path:" >&2
  printf '%s\n' "$outside" >&2
  exit 1
fi

git add -A -- "$package_path"
after=$(git diff --cached --binary --full-index HEAD -- "$package_path" | sha256sum)
if [[ "$before" != "$after" ]]; then
  echo "Updater changed the reviewed package; it is not idempotent" >&2
  exit 1
fi

nix fmt -- --ci "$package_path"
new_version=$(nix eval --raw ".#$package.version")
new_source=
if [[ -n "$old_source" ]]; then
  new_source=$(.github/scripts/package_source.sh . "$package")
fi
version_state=$(.github/scripts/classify_version.sh "$old_version" "$new_version" "$old_source" "$new_source")
case "$version_policy:$version_state" in
  advanced:advanced | advanced:revised) ;;
  unchanged:unchanged)
    if [[ "$new_version" != "$old_version" ]]; then
      echo "Package version must be $version_policy: $old_version -> $new_version" >&2
      exit 1
    fi
    ;;
  *)
    echo "Package version must be $version_policy: $old_version -> $new_version ($version_state)" >&2
    exit 1
    ;;
esac

printf '%s' "$new_version" > "$new_version_file"
