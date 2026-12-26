#!/usr/bin/env bash
set -euo pipefail

URL="${1:-$(cat)}"
[ -n "${URL:-}" ] || {
  echo "usage: sign-url.sh <url>" >&2
  exit 1
}

if ! command -v jq >/dev/null 2>&1; then
  echo "sign-url.sh: jq is required to parse the GetSign response" >&2
  exit 1
fi

SIGNED="$(curl -fsS --retry 3 --connect-timeout 15 --max-time 60 -X POST \
  'https://im.qq.com/http2rpc/gotrpc/noauth/trpc.qqntv2.urlsign.UrlSign/GetSign' \
  -H 'Content-Type: application/json' \
  -H 'x-oidb: {"uint32_command":"0x9b8e","uint32_service_type":1}' \
  --data "$(jq -nc --arg url "$URL" '{ url: $url }')" \
  | jq -er '.data.url // empty')"

printf '%s\n' "${SIGNED:-$URL}"
