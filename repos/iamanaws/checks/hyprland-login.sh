#!/usr/bin/env bash
set -euo pipefail
profile=$1

# Stub the compositor in the sandbox. An interactive tty1 login must exec it.
printf '#!%s\necho hyprland\n' "$BASH" > start-hyprland
chmod +x start-hyprland
export PATH="$PWD:$PATH"

login() {
  local expected=$1 actual
  actual=$(TEST_TTY=$2 XDG_SESSION_TYPE=$3 DISPLAY=${4:-} WAYLAND_DISPLAY=${5:-} \
    bash --noprofile --norc "${6:--ic}" '
      tty() { echo "$TEST_TTY"; }
      source "$1"
      echo shell
    ' bash "$profile" 2>stderr)
  if [[ $actual != "$expected" ]]; then
    echo "Login on $2 ($3) expected $expected, got $actual" >&2
    cat stderr >&2
    exit 1
  fi
}

login "$2" /dev/tty1 tty
login shell /dev/tty2 tty
login shell /dev/tty1 wayland
login shell /dev/tty1 tty :0
login shell /dev/tty1 tty '' wayland-0
login shell /dev/tty1 tty '' '' -c
