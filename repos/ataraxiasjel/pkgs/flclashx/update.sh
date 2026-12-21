#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl jq yq-go nix-prefetch-git python3 nixfmt coreutils gnused gnugrep
# Refresh the source-derived literals and the Dart lock conversion after
# nix-update bumps version and the source/subpackage hashes.
# Usage: update.sh <package-dir>

set -euo pipefail

PKG_DIR="${1:?usage: update.sh <package-dir>}"
FILE="$PKG_DIR/default.nix"
LOCK_JSON="$PKG_DIR/pubspec.lock.json"

if [[ ! -f "$FILE" ]]; then
  echo "error: $FILE not found" >&2
  exit 1
fi

VERSION="$(sed -nE 's/^[[:space:]]*version = "([^"]+)";$/\1/p' "$FILE" | head -n 1)"
if [[ -z "$VERSION" ]]; then
  echo "error: could not parse version from $FILE" >&2
  exit 1
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

CURL=(curl -fsSL)
if [[ -n "${GITHUB_TOKEN:-}" ]]; then
  CURL+=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
fi

base="https://raw.githubusercontent.com/flclashx/FlClashX/v${VERSION}"
"${CURL[@]}" "$base/pubspec.lock" -o "$tmp/pubspec.lock"
"${CURL[@]}" "$base/pubspec.yaml" -o "$tmp/pubspec.yaml"
"${CURL[@]}" "$base/build_config.yaml" -o "$tmp/build_config.yaml"
"${CURL[@]}" "$base/.github/workflows/build.yaml" -o "$tmp/build.yaml"

required() {
  local name="$1"
  shift
  local value
  value="$("$@")"
  if [[ -z "$value" || "$value" == "null" ]]; then
    echo "error: could not read $name from upstream v$VERSION" >&2
    exit 1
  fi
  printf '%s' "$value"
}

core_version="$(required core_version yq -r '.core_version' "$tmp/build_config.yaml")"
core_name="$(required core_name yq -r '.core_name' "$tmp/build_config.yaml")"
helper_name="$(required helper_name yq -r '.helper_name' "$tmp/build_config.yaml")"
tags="$(required tags yq -r '.tags' "$tmp/build_config.yaml")"
go_ldflags="$(required go_ldflags yq -r '.go_ldflags' "$tmp/build_config.yaml")"
root_sdk="$(required environment.sdk yq -r '.environment.sdk' "$tmp/pubspec.yaml")"

# Git dependencies carry no hash in pubspec.lock; fetch each one so the
# gitHashes map stays in step with the lock.
: > "$tmp/git_hashes.tsv"
while IFS=$'\t' read -r name url rev; do
  [[ -n "$name" ]] || continue
  if [[ -z "$url" || -z "$rev" ]]; then
    echo "error: incomplete git dependency entry for $name" >&2
    exit 1
  fi
  hash="$(nix-prefetch-git --url "$url" --rev "$rev" | jq -er '.hash')"
  printf '%s\t%s\n' "$name" "$hash" >> "$tmp/git_hashes.tsv"
done < <(yq -r '
  .packages | to_entries[]
  | select(.value.source == "git")
  | [.key, .value.description.url, (.value.description["resolved-ref"] // .value.description.ref)]
  | join("\t")
' "$tmp/pubspec.lock")

# Track the SQLite amalgamation pin rather than downloading a prebuilt binary.
sqlite_name="$(sed -nE 's/^[[:space:]]*SQLITE: *(sqlite-amalgamation-[0-9]+)$/\1/p' "$tmp/build.yaml" | head -n 1)"
sqlite_hex="$(sed -nE 's/^[[:space:]]*SQLITE_SHA256: *([0-9a-f]{64})$/\1/p' "$tmp/build.yaml" | head -n 1)"
sqlite_year="$(sed -nE 's/.*https:\/\/sqlite\.org\/([0-9]{4})\/\$SQLITE\.zip.*/\1/p' "$tmp/build.yaml" | head -n 1)"
if [[ -n "$sqlite_name" && -n "$sqlite_hex" && -n "$sqlite_year" ]]; then
  sqlite_version="${sqlite_name#sqlite-amalgamation-}"
  sqlite_hash="$(python3 - "$sqlite_hex" <<'PY'
import base64
import sys
print("sha256-" + base64.b64encode(bytes.fromhex(sys.argv[1])).decode())
PY
)"
else
  sqlite_version=""
  sqlite_hash=""
  sqlite_year=""
fi

yq eval --output-format=json --prettyPrint "$tmp/pubspec.lock" > "$LOCK_JSON.new"

UPDATE_FILE="$FILE" \
UPDATE_CORE_VERSION="$core_version" \
UPDATE_CORE_NAME="$core_name" \
UPDATE_HELPER_NAME="$helper_name" \
UPDATE_GO_TAGS="$tags" \
UPDATE_GO_LDFLAGS="$go_ldflags" \
UPDATE_ROOT_SDK="$root_sdk" \
UPDATE_GIT_HASHES_FILE="$tmp/git_hashes.tsv" \
UPDATE_SQLITE_VERSION="$sqlite_version" \
UPDATE_SQLITE_YEAR="$sqlite_year" \
UPDATE_SQLITE_HASH="$sqlite_hash" \
python3 - <<'PY'
import os
import re
import shlex
from pathlib import Path

path = Path(os.environ["UPDATE_FILE"])
text = path.read_text()


def nix_str(value: str) -> str:
    escaped = (
        value.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("${", "\\${")
    )
    return f'"{escaped}"'


def replace_one(pattern: str, replacement: str, what: str, *, multiline: bool = False) -> None:
    global text
    flags = re.MULTILINE | (re.DOTALL if multiline else 0)
    text, count = re.subn(pattern, replacement, text, count=1, flags=flags)
    if count != 1:
        raise SystemExit(f"error: could not update {what} in {path}")


def replace_literal(name: str, value: str) -> None:
    replace_one(
        rf'^  {re.escape(name)} = ".*";$',
        f"  {name} = {nix_str(value)};",
        name,
    )


replace_literal("coreVersion", os.environ["UPDATE_CORE_VERSION"])
replace_literal("coreName", os.environ["UPDATE_CORE_NAME"])
replace_literal("helperName", os.environ["UPDATE_HELPER_NAME"])
replace_literal("rootSdkConstraint", os.environ["UPDATE_ROOT_SDK"])

tags = [part.strip() for part in os.environ["UPDATE_GO_TAGS"].split(",") if part.strip()]
if not tags:
    raise SystemExit("error: upstream build_config.yaml has no tags")
replace_one(
    r"^  goTags = \[.*?\];$",
    "  goTags = [ " + " ".join(nix_str(tag) for tag in tags) + " ];",
    "goTags",
    multiline=True,
)

ldflags = shlex.split(os.environ["UPDATE_GO_LDFLAGS"])
if not ldflags:
    raise SystemExit("error: upstream build_config.yaml has no go_ldflags")
replace_one(
    r"^  goLdflags = \[.*?\];$",
    "  goLdflags = [ " + " ".join(nix_str(flag) for flag in ldflags) + " ];",
    "goLdflags",
    multiline=True,
)

git_hashes: list[tuple[str, str]] = []
for line in Path(os.environ["UPDATE_GIT_HASHES_FILE"]).read_text().splitlines():
    if not line:
        continue
    name, hash_value = line.split("\t", 1)
    git_hashes.append((name, hash_value))


def attr_name(name: str) -> str:
    if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_']*", name):
        return name
    return nix_str(name)


if git_hashes:
    entries = "\n".join(
        f"    {attr_name(name)} = {nix_str(hash_value)};"
        for name, hash_value in git_hashes
    )
    git_block = f"  gitHashes = {{\n{entries}\n  }};"
else:
    git_block = "  gitHashes = { };"

replace_one(r"^  gitHashes = \{.*?\n  \};$", git_block, "gitHashes", multiline=True)

if os.environ["UPDATE_SQLITE_VERSION"]:
    replace_literal("sqliteVersion", os.environ["UPDATE_SQLITE_VERSION"])
    replace_literal("sqliteYear", os.environ["UPDATE_SQLITE_YEAR"])
    replace_literal("sqliteHash", os.environ["UPDATE_SQLITE_HASH"])

path.write_text(text)
PY

mv "$LOCK_JSON.new" "$LOCK_JSON"
nixfmt "$FILE"

echo "flclashx: refreshed source-derived config for v$VERSION"
