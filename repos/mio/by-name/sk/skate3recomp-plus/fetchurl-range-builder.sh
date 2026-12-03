#!/usr/bin/env bash
# Nixpkgs' fetchurl builder always uses curl -C -, which cannot be combined
# with --range. This builder fetches one pinned ZIP member range as a flat FOD.
set -euo pipefail

source "$NIX_ATTRS_SH_FILE"

curlArgs=(
  --fail
  --location
  --silent
  --show-error
  --retry 3
  --connect-timeout="${NIX_CONNECT_TIMEOUT:-15}"
  --user-agent="Nixpkgs/$nixpkgsVersion"
  --range "$range"
)

if [[ -f "${SSL_CERT_FILE:-/no-cert-file.crt}" ]]; then
  curlArgs+=(--cacert "$SSL_CERT_FILE")
else
  curlArgs+=(--insecure)
fi

curl "${curlArgs[@]}" "$rangeUrl" --output "$out"
