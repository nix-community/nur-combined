#!/usr/bin/env bash
# Usage: scripts/test_hapi.sh [HAPI_OUT]
# A private network namespace is required: never touch a live hub or runner.
set -euo pipefail
case $# in
  0) out=$(nix build --no-link --print-out-paths .#hapi) ;;
  1) out=$(realpath "$1") ;;
  *) echo "usage: $0 [HAPI_OUT]" >&2; exit 2 ;;
esac
exec bwrap --unshare-all --die-with-parent --ro-bind /nix/store /nix/store \
  --ro-bind /usr /usr --ro-bind-try /run/current-system/sw /run/current-system/sw \
  --ro-bind-try /bin /bin --ro-bind-try /lib /lib --ro-bind-try /lib64 /lib64 \
  --proc /proc --dev /dev --tmpfs /tmp --dir /tmp/home --dir /tmp/work \
  --clearenv --setenv PATH "$out/bin:$PATH" --setenv USER test --setenv HOME /tmp/home \
  --setenv HAPI_HOME /tmp/home/.hapi --setenv XDG_DATA_HOME /tmp/data \
  --setenv XDG_CACHE_HOME /tmp/cache --setenv XDG_CONFIG_HOME /tmp/config \
  --setenv XDG_STATE_HOME /tmp/state --setenv XDG_RUNTIME_DIR /tmp/run \
  --chdir /tmp/work bash -euo pipefail <<'SH'
mkdir -m 700 "$XDG_RUNTIME_DIR"
export HAPI_LISTEN_HOST=127.0.0.1 HAPI_LISTEN_PORT=3006 HAPI_API_URL=http://127.0.0.1:3006
hapi hub > /tmp/hub.log 2>&1 &
hub=$!
trap 'kill "$hub" 2>/dev/null || true; wait "$hub" || true' EXIT
for i in {1..80}; do
  if curl -qfs --max-time 1 "$HAPI_API_URL/" > /tmp/index.html; then break; fi
  sleep 0.25
done
grep -qi '<html' /tmp/index.html
grep -F 'Tunnel: disabled' /tmp/hub.log
grep -E 'Android push: (off|disabled)' /tmp/hub.log
grep -E 'iOS push: (off|disabled)' /tmp/hub.log
timeout 15 hapi runner start --workspace-root /tmp/work > /tmp/start.log 2>&1
trap 'timeout 10 hapi runner stop >/dev/null 2>&1 || true; kill "$hub" 2>/dev/null || true; wait "$hub" || true' EXIT
timeout 10 hapi runner status > /tmp/status.log 2>&1
grep -iE '(is running|running at|running with|status: running)' /tmp/status.log
timeout 10 hapi runner stop
kill -TERM "$hub"
wait "$hub"
trap - EXIT
echo "HAPI web UI and local runner OK"
SH
