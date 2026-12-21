#!/usr/bin/env bash
# Every package this repository can cache, for mzwing/nix-actions' distributed-build workflow
set -euo pipefail

nix eval --json --impure --file ci/targets.nix >"$1"
