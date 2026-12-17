#!@runtimeShell@
set -eu

# NixOS-native helper for Cheip OS: delegates power, network, Bluetooth, time,
# and power-profile actions to standard systemd/NetworkManager/BlueZ/Polkit
# interfaces without requiring doas, apk, or OpenRC.

case "${1:-}" in
  power)
    case "${2:-}" in
      off) exec systemctl poweroff ;;
      reboot) exec systemctl reboot ;;
      *) echo "usage: cheip-helper power off|reboot" >&2; exit 2 ;;
    esac
    ;;
  wifi-connect)
    IFS= read -r SSID || exit 2
    IFS= read -r _UUID || exit 2
    IFS= read -r _BYTES || exit 2
    IFS= read -r PSK || exit 2
    [ -n "$SSID" ] || exit 2
    nmcli connection delete id "$SSID" >/dev/null 2>&1 || true
    exec nmcli --wait 40 device wifi connect "$SSID" password "$PSK"
    ;;
  netreset)
    nmcli -t -f UUID,TYPE connection show 2>/dev/null | while IFS=: read -r uuid type; do
      case "$type" in
        *wireless*|*wifi*) nmcli connection delete uuid "$uuid" >/dev/null 2>&1 || true ;;
      esac
    done
    ;;
  bt)
    case "${2:-}" in
      on)
        rfkill unblock bluetooth >/dev/null 2>&1 || true
        timeout 8 bluetoothctl power on >/dev/null 2>&1
        ;;
      off)
        timeout 8 bluetoothctl power off >/dev/null 2>&1 || true
        rfkill block bluetooth >/dev/null 2>&1 || true
        ;;
      *) echo "usage: cheip-helper bt on|off" >&2; exit 2 ;;
    esac
    ;;
  btctl)
    shift
    exec bluetoothctl "$@"
    ;;
  airplane)
    case "${2:-}" in
      on)
        nmcli radio all off >/dev/null 2>&1 || true
        rfkill block all >/dev/null 2>&1 || true
        ;;
      off)
        rfkill unblock all >/dev/null 2>&1 || true
        nmcli radio all on >/dev/null 2>&1 || true
        ;;
      *) echo "usage: cheip-helper airplane on|off" >&2; exit 2 ;;
    esac
    ;;
  tz)
    [ -n "${2:-}" ] || exit 2
    exec timedatectl set-timezone "$2"
    ;;
  autotime)
    case "${2:-}" in
      on) exec timedatectl set-ntp true ;;
      off) exec timedatectl set-ntp false ;;
      *) exit 2 ;;
    esac
    ;;
  devname)
    n="${2:-}"
    [ -n "$n" ] || exit 2
    hostnamectl hostname "$n" >/dev/null 2>&1 || true
    timeout 6 bluetoothctl system-alias "$n" >/dev/null 2>&1 || true
    ;;
  saver)
    if command -v powerprofilesctl >/dev/null 2>&1; then
      case "${2:-}" in
        on) powerprofilesctl set power-saver >/dev/null 2>&1 || true ;;
        off) powerprofilesctl set balanced >/dev/null 2>&1 || true ;;
      esac
    fi
    ;;
  governor)
    if command -v powerprofilesctl >/dev/null 2>&1; then
      case "${2:-}" in
        powersave) powerprofilesctl set power-saver >/dev/null 2>&1 || true ;;
        performance) powerprofilesctl set performance >/dev/null 2>&1 || true ;;
        *) powerprofilesctl set balanced >/dev/null 2>&1 || true ;;
      esac
    fi
    ;;
  # Phone/Lumia-specific actions that should be safe no-ops on NixOS desktops
  # (audio routing is handled by PipeWire; CPU/GPU overclock & OTA apk are N/A).
  ui|audio-route|flag|stable|i2cscan|cpu-apply|boost|browser)
    exit 0
    ;;
  *)
    echo "cheip-helper: action '${1:-}' is managed declaratively on NixOS" >&2
    exit 1
    ;;
esac
