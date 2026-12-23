#!/usr/bin/env bash
# update.sh VERSION: move the package to a public release of the scanner.
# It checks the source archive against the SHA-256 list of the release, then writes the version,
# the hash and Cargo.lock. Read the difference before you commit it.
set -euo pipefail

if [[ $# -ne 1 || ! $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Usage: $0 VERSION, for example $0 0.14.1" >&2
  exit 2
fi

version=$1
package=$(cd -- "$(dirname -- "$0")" && pwd)/pkgs/qrcode-barcode-scanner
release=https://github.com/qrcode-ai-com/qrcode-barcode-scanner-rust/releases/download/v$version
name=qrcode-barcode-scanner-cli-$version
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT

curl -fsSL -o "$work/$name-source.tar.gz" "$release/$name-source.tar.gz"
curl -fsSL -o "$work/SHA256SUMS" "$release/$name-SHA256SUMS"
expected=$(awk -v file="$name-source.tar.gz" '$2 == file { print $1 }' "$work/SHA256SUMS")
actual=$(openssl dgst -sha256 -r "$work/$name-source.tar.gz" | cut -d ' ' -f 1)
if [[ -z $expected || $expected != "$actual" ]]; then
  echo "The archive does not match the SHA-256 list of the release" >&2
  exit 1
fi

hash=sha256-$(openssl dgst -sha256 -binary "$work/$name-source.tar.gz" | openssl base64 -A)
tar -xzOf "$work/$name-source.tar.gz" "$name-source/Cargo.lock" >"$work/Cargo.lock"
awk -v version="$version" -v hash="$hash" '
  /^  version = "/ { print "  version = \"" version "\";"; next }
  /^    hash = "sha256-/ { print "    hash = \"" hash "\";"; next }
  { print }
' "$package/package.nix" >"$work/package.nix"
cp "$work/package.nix" "$package/package.nix"
cp "$work/Cargo.lock" "$package/Cargo.lock"
echo "qrcode-barcode-scanner is now at $version"
