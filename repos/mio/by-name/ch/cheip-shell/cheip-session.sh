#!@runtimeShell@
set -u

export XDG_CURRENT_DESKTOP=cheip
export XDG_SESSION_DESKTOP=cheip
export DESKTOP_SESSION=cheip
export XDG_SESSION_TYPE=wayland
export NO_AT_BRIDGE=1
export GTK_A11Y=none

if [ -z "${XDG_RUNTIME_DIR:-}" ]; then
  export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi
mkdir -p "$XDG_RUNTIME_DIR" 2>/dev/null || true
chmod 700 "$XDG_RUNTIME_DIR" 2>/dev/null || true

# Load system (NixOS module) and per-user session overrides if present.
# shellcheck disable=SC1091
[ -r /etc/cheip/session.env ] && . /etc/cheip/session.env
# shellcheck disable=SC1091
[ -r "${XDG_CONFIG_HOME:-$HOME/.config}/cheip/session.env" ] && . "${XDG_CONFIG_HOME:-$HOME/.config}/cheip/session.env"

if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
  export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
  if [ ! -S "$XDG_RUNTIME_DIR/bus" ] && command -v dbus-daemon >/dev/null 2>&1; then
    dbus-daemon --session --fork --nopidfile --address="$DBUS_SESSION_BUS_ADDRESS" >/dev/null 2>&1 || true
  fi
fi

# Hide desktop titlebar buttons (minimize/maximize/close) on GTK 3/4 apps:
# Cheip OS manages windows fullscreen for touchscreens.
for v in 3.0 4.0; do
  f="${XDG_CONFIG_HOME:-$HOME/.config}/gtk-$v/settings.ini"
  if ! grep -q '^gtk-decoration-layout=$' "$f" 2>/dev/null; then
    mkdir -p "${f%/*}"
    if grep -q '^\[Settings\]' "$f" 2>/dev/null; then
      sed -i '/^gtk-decoration-layout/d; /^\[Settings\]/a gtk-decoration-layout=' "$f"
    else
      printf '[Settings]\ngtk-decoration-layout=\n' >> "$f"
    fi
  fi
done

# Select DRM/KMS renderer: prefer GPU (FemtoVG/EGL) when a render node exists,
# falling back to software after repeated early crashes or when no GPU node exists.
if [ -z "${SLINT_BACKEND:-}" ]; then
  case "${CHEIP_RENDERER_MODE:-auto}" in
    femtovg)
      export SLINT_BACKEND=linuxkms-femtovg
      ;;
    software)
      export SLINT_BACKEND=linuxkms-software
      ;;
    *)
      F="$XDG_RUNTIME_DIR/gpu-ui-fails"
      T="$XDG_RUNTIME_DIR/gpu-ui-started"
      now=$(cut -d. -f1 /proc/uptime)
      last=$(cat "$T" 2>/dev/null || echo 0)
      n=$(cat "$F" 2>/dev/null || echo 0)
      if [ -e "$XDG_RUNTIME_DIR/gpu-ui-planned" ]; then
        rm -f "$XDG_RUNTIME_DIR/gpu-ui-planned"
        n=0
      elif [ -e "$T" ] && [ $((now - last)) -lt 120 ]; then
        n=$((n + 1))
      else
        n=0
      fi
      echo "$n" > "$F" 2>/dev/null || true
      echo "$now" > "$T" 2>/dev/null || true
      if [ -e /dev/dri/renderD128 ] && [ "$n" -lt 2 ]; then
        export SLINT_BACKEND=linuxkms-femtovg
      else
        export SLINT_BACKEND=linuxkms-software
      fi
      ;;
  esac
fi

# On NixOS with systemd-logind or seatd, keep libseat's default backend so DRM
# and libinput devices are opened cleanly via TakeDevice for unprivileged users.
if [ -z "${LIBSEAT_BACKEND:-}" ] && [ -z "${XDG_SESSION_ID:-}" ] && [ ! -S /run/seatd.sock ]; then
  export LIBSEAT_BACKEND=noop
fi

# Auto-scale for phones, tablets, 2-in-1 laptops, and touchscreen monitors when
# SLINT_SCALE_FACTOR is not explicitly configured.
if [ -z "${SLINT_SCALE_FACTOR:-}" ]; then
  mode=""
  is_dsi=0
  for st in /sys/class/drm/card*-*/status; do
    [ -r "$st" ] || continue
    if [ "$(cat "$st" 2>/dev/null)" = "connected" ]; then
      dir="${st%/status}"
      mode=$(head -n 1 "$dir/modes" 2>/dev/null || true)
      case "$dir" in
        *-DSI-*) is_dsi=1 ;;
      esac
      [ -n "$mode" ] && break
    fi
  done

  if [ -n "$mode" ]; then
    w="${mode%%x*}"
    h="${mode#*x}"
    h="${h%%[^0-9]*}"
    if [ -n "$w" ] && [ -n "$h" ] && [ "$w" -gt 0 ] 2>/dev/null && [ "$h" -gt 0 ] 2>/dev/null; then
      if [ "$is_dsi" -eq 1 ] && [ "$w" -lt "$h" ] && [ "$w" -ge 720 ]; then
        # Portrait mobile DSI panel: 360 logical points wide.
        SLINT_SCALE_FACTOR=$(awk "BEGIN { printf \"%.3f\", $w / 360 }")
      else
        # Landscape/tablet/desktop touchscreen: target >= 600 logical px on
        # the shorter edge so Cheip OS enables its two-pane tablet layout.
        short=$w
        [ "$h" -lt "$short" ] && short=$h
        if [ "$short" -ge 2000 ]; then
          SLINT_SCALE_FACTOR=3
        elif [ "$short" -ge 1400 ]; then
          SLINT_SCALE_FACTOR=2
        elif [ "$short" -ge 1000 ]; then
          SLINT_SCALE_FACTOR=1.5
        elif [ "$short" -ge 800 ]; then
          SLINT_SCALE_FACTOR=1.25
        else
          SLINT_SCALE_FACTOR=1
        fi
      fi
    fi
  fi
  export SLINT_SCALE_FACTOR="${SLINT_SCALE_FACTOR:-1.5}"
fi

exec @out@/bin/cheip-shell "$@"
