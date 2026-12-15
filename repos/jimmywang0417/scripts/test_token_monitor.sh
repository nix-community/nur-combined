#!/usr/bin/env bash
# Optional GUI test on Linux with Bubblewrap, KDE 6, XWayland and xdotool.
set -euo pipefail
case $# in
  0) out=$(nix build --no-link --print-out-paths .#token-monitor) ;;
  1) out=$(realpath "$1") ;;
  *) echo "usage: $0 [TOKEN_MONITOR_OUT]" >&2; exit 2 ;;
esac

# A session monitor must never see the developer's home or session bus.
timeout 55 bwrap --unshare-all --new-session --die-with-parent --clearenv \
  --ro-bind /nix/store /nix/store --ro-bind /usr /usr --ro-bind /etc /etc \
  --ro-bind-try /bin /bin --ro-bind-try /lib /lib --ro-bind-try /lib64 /lib64 \
  --ro-bind /sys /sys --dev /dev --proc /proc --tmpfs /run --tmpfs /tmp \
  --ro-bind-try /run/current-system/sw /run/current-system/sw \
  --setenv PATH /run/current-system/sw/bin:/usr/bin:/bin --setenv LANG C.UTF-8 \
  --setenv HOME /tmp/home --setenv XDG_CONFIG_HOME /tmp/home/.config \
  --setenv XDG_CACHE_HOME /tmp/cache --setenv XDG_DATA_HOME /tmp/data \
  --setenv XDG_STATE_HOME /tmp/state --setenv XDG_RUNTIME_DIR /tmp/run \
  --perms 0700 --dir /tmp/run --setenv MONITOR "$out/bin/token-monitor" --chdir /tmp \
  -- dbus-run-session -- bash -seu <<'SESSION'
mkdir -m700 "$HOME"
mkdir -m1777 /tmp/.X11-unix
export XWAYLAND_NO_GLAMOR=1 KWIN_COMPOSE=Q QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1
if [[ -f /usr/share/glvnd/egl_vendor.d/50_mesa.json ]]; then
  export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json
fi
"$MONITOR" --version
cat >/tmp/check-window <<'WINDOW'
#!/usr/bin/env bash
set -eu
"$MONITOR" --ozone-platform=x11 >/tmp/app.log 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
for i in {1..80}; do
  if xdotool search --onlyvisible --name 'Token Monitor' >/dev/null 2>&1; then
    test -d "$XDG_CONFIG_HOME/Token Monitor"
    readlink "/proc/$pid/exe" | grep -E '^/nix/store/.*-electron-.*'
    kill -TERM "$pid"
    wait "$pid" || test "$?" -eq 143
    trap - EXIT
    touch /tmp/window-ok
    exit 0
  fi
  kill -0 "$pid" 2>/dev/null || break
  sleep .25
done
tail -n 15 /tmp/app.log >&2
exit 1
WINDOW
chmod +x /tmp/check-window
kwin_wayland --virtual --no-lockscreen --no-global-shortcuts --xwayland \
  --socket wayland-test --exit-with-session /tmp/check-window
test -e /tmp/window-ok
echo 'Token Monitor window and shared Electron OK'
SESSION
