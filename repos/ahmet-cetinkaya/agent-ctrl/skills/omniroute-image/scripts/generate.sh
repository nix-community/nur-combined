#!/usr/bin/env bash
# Generate one image through the OmniRoute gateway and write it to a file.
# Usage: generate.sh "<prompt>" <output-file>
# The file holds the format the model returns (Antigravity: JPEG), whatever the extension says.
#
# Order of attempts, stopping at the first image:
#   1. the model that worked last time (cached),
#   2. the models in OMNIROUTE_IMAGE_MODELS, best first,
#   3. models the gateway lists as image models, up to DISCOVERY_ATTEMPT_LIMIT of them.
set -u

readonly DEFAULT_MODELS="codex/gpt-image-2.5-flare,antigravity/gemini-3.1-flash-image"
readonly REQUEST_TIMEOUT_SECONDS=170
readonly LIST_TIMEOUT_SECONDS=20
readonly DISCOVERY_ATTEMPT_LIMIT=10
readonly ATTEMPTS_PER_MODEL=2
readonly CACHE_FILE="${XDG_CACHE_HOME:-$HOME/.cache}/omniroute-image/last-working-model"

if [ $# -ne 2 ]; then
  echo "usage: generate.sh \"<prompt>\" <output-file>" >&2
  exit 2
fi
prompt=$1
output_path=$2

# Claude Code already exports the gateway under the ANTHROPIC_* names.
base_url=${OMNIROUTE_BASE_URL:-${ANTHROPIC_BASE_URL:-}}
auth_token=${OMNIROUTE_AUTH_TOKEN:-${ANTHROPIC_AUTH_TOKEN:-}}
if [ -z "$base_url" ] || [ -z "$auth_token" ]; then
  echo "error: set OMNIROUTE_BASE_URL and OMNIROUTE_AUTH_TOKEN (the base URL already ends in /v1)" >&2
  exit 2
fi
for required_tool in curl jq base64; do
  command -v "$required_tool" >/dev/null || { echo "error: $required_tool is required" >&2; exit 2; }
done

request_body_file=$(mktemp)
response_file=$(mktemp)
trap 'rm -f "$request_body_file" "$response_file"' EXIT

# Models already tried in this run, so the later stages never repeat a failed request.
declare -A attempted_models=()

# The gateway has answered 403 "Verify your account" and then succeeded on the very next request,
# so these statuses are worth one more try on the same model.
is_transient_status() {
  case $1 in
    403 | 429 | 5??) return 0 ;;
    *) return 1 ;;
  esac
}

# Send one image request. Prints the HTTP status code; the body goes to $response_file.
request_image() {
  jq -n --arg model "$1" --arg prompt "$prompt" '{model: $model, prompt: $prompt, n: 1}' >"$request_body_file"
  curl -s -m "$REQUEST_TIMEOUT_SECONDS" -o "$response_file" -w '%{http_code}' \
    "$base_url/images/generations" \
    -H "Authorization: Bearer $auth_token" -H 'content-type: application/json' \
    --data @"$request_body_file"
}

# Request one image from one model. Returns 0 and writes the file on success.
try_model() {
  local model=$1 attempt http_status reason
  attempted_models[$model]=1
  for ((attempt = 1; attempt <= ATTEMPTS_PER_MODEL; attempt++)); do
    http_status=$(request_image "$model")
    if [ "$http_status" = "200" ] && jq -e '.data[0].b64_json' "$response_file" >/dev/null 2>&1; then
      jq -r '.data[0].b64_json' "$response_file" | base64 -d >"$output_path"
      return 0
    fi
    is_transient_status "$http_status" || break
  done
  reason=$(jq -r '.error.message // "no image in response"' "$response_file" 2>/dev/null | cut -c1-160)
  echo "skip: $model ($http_status) $reason" >&2
  return 1
}

remember_working_model() {
  mkdir -p "$(dirname "$CACHE_FILE")"
  printf '%s\n' "$1" >"$CACHE_FILE"
}

finish_with() {
  remember_working_model "$1"
  echo "ok: $1 -> $output_path"
  exit 0
}

# Print the image model IDs the gateway lists, one per line. Prints nothing on any failure.
list_gateway_image_models() {
  curl -s -m "$LIST_TIMEOUT_SECONDS" "$base_url/images/generations" \
    -H "Authorization: Bearer $auth_token" | jq -r '.data[]?.id // empty' 2>/dev/null
}

cached_model=""
[ -r "$CACHE_FILE" ] && cached_model=$(head -n 1 "$CACHE_FILE")

IFS=',' read -r -a configured_models <<<"${OMNIROUTE_IMAGE_MODELS:-$DEFAULT_MODELS}"
for model in $cached_model "${configured_models[@]}"; do
  [ -n "${attempted_models[$model]:-}" ] && continue
  try_model "$model" && finish_with "$model"
done

echo "note: the model chain failed, trying models the gateway lists" >&2
discovery_attempts=0
while IFS= read -r model; do
  [ -z "$model" ] && continue
  [ -n "${attempted_models[$model]:-}" ] && continue
  [ "$discovery_attempts" -ge "$DISCOVERY_ATTEMPT_LIMIT" ] && break
  discovery_attempts=$((discovery_attempts + 1))
  try_model "$model" && finish_with "$model"
done < <(list_gateway_image_models)

echo "error: no model produced an image" >&2
exit 1
