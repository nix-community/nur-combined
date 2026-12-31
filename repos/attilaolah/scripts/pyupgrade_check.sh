#!/usr/bin/env bash

# Check copies so pyupgrade never modifies the original files.
status=0
dir=$(mktemp -d) || exit 1
trap 'rm -rf -- "$dir"' EXIT

for file do
  if ! cp -- "$file" "$dir/source.py"; then
    printf 'Could not copy: %s\n' "$file" >&2
    status=1
    continue
  fi
  # The locked pyupgrade does not yet provide a Python 3.16 target.
  if ! pyupgrade --py315-plus "$dir/source.py" > "$dir/output" 2>&1; then
    printf 'pyupgrade failed or would change: %s\n' "$file" >&2
    cat -- "$dir/output" >&2
    status=1
  fi
done

exit "$status"
