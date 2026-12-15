#!/usr/bin/env bash
# Optional integration test for a Linux host with KDE 6, gdbus and Bubblewrap.
set -euo pipefail
if [[ $# == 0 ]]; then
  tray=$(nix build --no-link --print-out-paths .#paseo-tray)
  cli=$(nix build --no-link --print-out-paths .#paseo-bun)
elif [[ $# == 2 ]]; then
  tray=$(realpath "$1")
  cli=$(realpath "$2")
else
  echo "usage: $0 [PASEO_TRAY_OUT PASEO_OR_BUN_OUT]" >&2
  exit 2
fi

# Use a fresh PID namespace, loopback-only network and private D-Bus. No host
# home directory, session bus or display socket is mounted in this namespace.
timeout 150 bwrap --unshare-all --die-with-parent --new-session --clearenv \
  --ro-bind /nix/store /nix/store --ro-bind /usr /usr --ro-bind /etc /etc \
  --ro-bind-try /bin /bin --ro-bind-try /lib /lib --ro-bind-try /lib64 /lib64 \
  --ro-bind /sys /sys --dev /dev --proc /proc --tmpfs /tmp --tmpfs /run \
  --ro-bind-try /run/current-system/sw /run/current-system/sw \
  --dir /tmp/home --dir /tmp/runtime --chdir /tmp/home \
  --setenv PATH /run/current-system/sw/bin:/usr/bin:/bin \
  --setenv XDG_DATA_DIRS /run/current-system/sw/share:/usr/share \
  --setenv HOME /tmp/home --setenv PASEO_HOME /tmp/home/.paseo \
  --setenv XDG_RUNTIME_DIR /tmp/runtime --setenv LANG C.UTF-8 \
  --setenv WAYLAND_DISPLAY wayland-smoke --setenv XDG_CURRENT_DESKTOP KDE \
  --setenv XDG_SESSION_TYPE wayland --setenv QT_QPA_PLATFORM wayland \
  -- dbus-run-session -- bash -s -- "$tray/bin/paseo-tray" "$cli/bin" <<'SESSION'
set -euo pipefail
chmod 700 "$XDG_RUNTIME_DIR"
export LIBGL_ALWAYS_SOFTWARE=1 KWIN_COMPOSE=Q QT_QUICK_BACKEND=software
mkdir -p "$HOME/.config/paseo-tray" "$PASEO_HOME"
if [[ -x "$2/paseo-bun" ]]; then
  printf 'cli_path = "%s/paseo-bun"\n' "$2" > "$HOME/.config/paseo-tray/config.toml"
else
  test -x "$2/paseo"
  export PATH="$2:$PATH"
fi
echo '{"version":1,"daemon":{"listen":"127.0.0.1:55595","relay":{"enabled":false},"mcp":{"enabled":false}}}' > "$PASEO_HOME/config.json"

kwin_wayland --virtual --no-lockscreen --no-global-shortcuts --no-kactivities \
  --socket "$WAYLAND_DISPLAY" &
for _ in {1..100}; do
  [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]] && break
  sleep .1
done
test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
kded6 &
watcher=(gdbus call --session --dest org.kde.StatusNotifierWatcher --object-path /StatusNotifierWatcher
         --method org.freedesktop.DBus.Properties.Get org.kde.StatusNotifierWatcher RegisteredStatusNotifierItems)
for _ in {1..100}; do
  "${watcher[@]}" >/dev/null 2>&1 && break
  sleep .1
done
# Confirm that activating Pair creates a real Wayland window. The protocol
# trace stays inside this disposable namespace, together with the test home.
WAYLAND_DEBUG=client "$1" 2>/tmp/tray.log &
pid=$!
for _ in {1..100}; do
  bus=$("${watcher[@]}" | grep -oE 'org.kde.StatusNotifierItem-[0-9]+-[0-9]+' || true)
  [[ -n "$bus" ]] && break
  sleep .1
done
test -n "$bus"
menu=(gdbus call --session --dest "$bus" --object-path /MenuBar --method)
layout() { "${menu[@]}" com.canonical.dbusmenu.GetLayout -- 0 -1 "['label','enabled']"; }
click() {
  local row
  row=$(layout | grep -oE '<\([0-9]+, \{[^}]*\}' | grep -F "<'$1" | grep -v '<false>')
  [[ "$row" =~ ^\<\(([0-9]+), ]]
  "${menu[@]}" com.canonical.dbusmenu.Event -- "${BASH_REMATCH[1]}" clicked '<int32 0>' 0
}
wait_status() {
  for _ in {1..100}; do
    [[ "$(layout)" == *"Status: $1"* ]] && return 0
    sleep .5
  done
  layout >&2
  return 1
}

wait_status stopped
click 'Start daemon'
wait_status running
click 'Pair a device'
for _ in {1..100}; do
  grep -qF 'set_title("Pair a device")' /tmp/tray.log && break
  sleep .1
done
grep -qF 'set_title("Pair a device")' /tmp/tray.log
[[ "$(layout)" == *'Relay: disabled'* ]]
click 'Stop daemon'
wait_status stopped
test ! -e "$PASEO_HOME/paseo.pid"
kill -TERM "$pid"
wait "$pid"
echo "KDE tray registration, startup, pairing window without relay and shutdown passed with $2"
SESSION
