#! /usr/bin/env nix-shell
#! nix-shell -i bash -p bash -p git -p jq -p nix
# shellcheck shell=bash
#
# Usage: changed-tests.sh <base-revision> [system]
#
# Print a JSON list of the `packageTests.<system>` whose derivations differ
# between <base-revision> and the working tree. This covers changes to the
# package itself, its dependencies in this repo, its module and its test.
#
# The list is empty if flake.lock differs, since a nixpkgs update changes
# nearly every test. This goes by file rather than by author because fixes are
# often pushed to Dependabot's branch.

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

base=$1
system=${2:-$(nix eval --raw --impure --expr 'builtins.currentSystem')}

if ! git diff --quiet "$base" -- flake.lock; then
  echo "flake.lock differs from $base, not running any tests" >&2
  echo '[]'
  exit 0
fi

tests() {
  nix eval --json "$1#packageTests.$system" --apply 'builtins.mapAttrs (_: test: test.drvPath)'
}

tmp=$(mktemp -d)
trap 'git worktree remove --force "$tmp/base" || true; rm -rf "$tmp"' EXIT
git worktree add --quiet --detach "$tmp/base" "$base"

tests . >"$tmp/new.json"
if ! tests "$tmp/base/NixOS" >"$tmp/old.json"; then
  echo "Could not evaluate the tests of $base, running all tests" >&2
  echo '{}' >"$tmp/old.json"
fi

jq --compact-output --null-input \
  --slurpfile old "$tmp/old.json" --slurpfile new "$tmp/new.json" \
  '$new[0] | to_entries | map(select(.value != $old[0][.key]) | .key)'
