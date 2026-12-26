#!/usr/bin/env bash
#
# dartsass.sh — a SASS_BIN-compatible wrapper around dart-sass via npx.
#
# Used ONLY to validate the harness itself: a correct sass implementation
# should score ~100% on the attempted (non-skipped) cases. If it doesn't,
# our normalization/comparison is wrong.
#
# Contract expected by run_spec.py's SASS_BIN:
#   <bin> [--style=expanded|compressed] <input-file>   -> CSS on stdout
#   deprecation/other warnings go to stderr (we capture stdout only).
#
# Follow the same 1.x oracle as CI. An unversioned npx invocation would
# silently run the 2.x language against the pinned 1.x expectations.
set -eu
if [ -z "${DART_SASS_VERSION:-}" ]; then
    here="$(cd "$(dirname "$0")" && pwd)"
    DART_SASS_VERSION="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["dart_sass"])' "$here/BASELINE.json")"
fi

exec npx --yes "sass@$DART_SASS_VERSION" --no-source-map "$@"
