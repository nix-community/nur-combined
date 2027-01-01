#!/bin/sh
# ccstatusline Custom Command widget: OmniRoute quota left for the provider behind the current model.
# Reads the status line JSON on stdin; prints e.g. "5h 72% 7d 18%", or nothing when unknown.
# Endpoints /api/usage/quota (connection -> provider) and /api/usage/provider-limits (windows) accept
# the session's own ANTHROPIC_AUTH_TOKEN, unlike /api/usage/om-usage which needs allowUsageCommand.
timeout_seconds=3
[ -n "$ANTHROPIC_BASE_URL" ] && [ -n "$ANTHROPIC_AUTH_TOKEN" ] || exit 0

model_id=$(jq -r '.model.id // empty' 2>/dev/null)
alias=${model_id%%/*}
case "$alias" in
  cc) provider=claude ;;
  cx) provider=codex ;;
  *) exit 0 ;;
esac

root=${ANTHROPIC_BASE_URL%/v1}
# The header goes to curl on stdin: arguments are readable by every process on the machine. printf is a shell builtin.
fetch() { printf 'Authorization: Bearer %s\n' "$ANTHROPIC_AUTH_TOKEN" | curl -fsS -m "$timeout_seconds" -H @- "$root/$1" 2>/dev/null; }
connections=$(fetch api/usage/quota) || exit 0
limits=$(fetch api/usage/provider-limits) || exit 0

# Several connections can serve one provider: show the most remaining per window.
printf '%s\n%s' "$connections" "$limits" | jq -rs --arg provider "$provider" '
  def window_name: if startswith("session") then "5h" elif startswith("weekly") then "7d" else empty end;
  .[0] as $c | .[1].caches as $l
  | [ $c.providers[] | select(.provider == $provider) | $l[.connectionId].quotas // {} | to_entries[] ]
  | map(select(.value.remainingPercentage != null) | {window: (.key | window_name), left: .value.remainingPercentage})
  | group_by(.window) | map("\(.[0].window) \(map(.left) | max)%")
  | sort | join(" ")' 2>/dev/null
exit 0
