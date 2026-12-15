#!/usr/bin/env bash
# Run from the repository or pass an already-built paseo-bun output.
# Requires bash, coreutils, jq, python3 and a working loopback interface.
set -euo pipefail

if [[ $# == 0 ]]; then
  out=$(nix build --no-link --print-out-paths .#paseo-bun)
elif [[ $# == 1 ]]; then
  out=$(realpath "$1")
else
  echo "usage: $0 [PASEO_BUN_OUT]" >&2
  exit 2
fi
bundle=$(realpath "$out/lib/paseo-bun")
scratch=$(mktemp -d)
home="$scratch/.paseo"
mkdir -p "$home" "$scratch/bin" "$scratch/run"
chmod 700 "$scratch/run"
cd "$scratch"

# Avoid discovering any real agent installations, tokens, CLI settings or sockets.
for program in bash sh env uname; do
  ln -s "$(type -P "$program")" "$scratch/bin/$program"
done
isolated=(
  env -i HOME="$scratch" PASEO_HOME="$home" PATH="$scratch/bin"
  SHELL="$scratch/bin/bash" TERM=xterm-256color TMPDIR="$scratch"
  XDG_CONFIG_HOME="$scratch/config" XDG_CACHE_HOME="$scratch/cache"
  XDG_DATA_HOME="$scratch/data" XDG_STATE_HOME="$scratch/state" XDG_RUNTIME_DIR="$scratch/run"
)
cli() { timeout 45 "${isolated[@]}" "$out/bin/paseo-bun" "$@"; }
cleanup() {
  if [[ -f "$home/paseo.pid" ]]; then
    cli daemon stop --home "$home" --force --timeout 3 >/dev/null 2>&1 || true
  fi
  rm -rf -- "$scratch"
}
trap cleanup EXIT

test "$(cli --version)" = "$(jq -r .upstreamVersion "$bundle/build-info.json")"
test "$("${isolated[@]}" "$out/bin/paseo-bun-desktop" --version)" = \
  "Paseo Bun Desktop $(jq -r .version "$bundle/desktop-info.json")"

address=$(python3 -I -c 'import socket
with socket.socket() as s:
    s.bind(("127.0.0.1", 0))
    print("127.0.0.1:%d" % s.getsockname()[1])')
cat >"$home/config.json" <<EOF
{"version":1,"daemon":{"listen":"$address","relay":{"enabled":false},"mcp":{"enabled":false}},
 "features":{"webUi":{"enabled":true},"dictation":{"enabled":false},"voiceMode":{"enabled":false}}}
EOF
pid=$(cli daemon start --home "$home" --timeout 30 --json | jq -er .pid)
test "$(readlink "/proc/$pid/exe")" = "$bundle/paseo-bun"
cli --host "$address" ls --json | jq -e '. == []' >/dev/null

# This is the tray's pairing command. Never enable relay to generate an offer.
if cli daemon pair --json --home "$home" >pair.log 2>&1; then
  echo 'Unexpected pairing offer with relay disabled' >&2
  exit 1
fi
grep -q RELAY_DISABLED pair.log

id=$(cli --host "$address" terminal create --cwd "$scratch" --name smoke --json | jq -er .id)
cli --host "$address" terminal send-keys "$id" "printf 'paseo-%s-ok\\n' pty" Enter
for _ in {1..30}; do
  output=$(cli --host "$address" terminal capture "$id")
  [[ "$output" == *paseo-pty-ok* ]] && break
  sleep 0.1
done
[[ "$output" == *paseo-pty-ok* ]]
cli --host "$address" terminal kill "$id"
cli daemon stop --home "$home" --timeout 10
test ! -e "$home/paseo.pid"
echo "Paseo Bun CLI, desktop version, daemon, pairing guard and PTY passed"
