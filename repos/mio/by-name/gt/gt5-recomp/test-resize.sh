#!/usr/bin/env bash
# Run inside an X11 session with an EWMH window manager (e.g. Openbox on Xvfb).
# Requires xdotool, wmctrl, xprop and a working Vulkan driver.
set -euo pipefail

launcher=${1:?Usage: test-resize.sh /path/to/bin/gt5-recomp}
work=$(mktemp -d)
trap 'kill "$game_pid" 2>/dev/null || true; wait "$game_pid" 2>/dev/null || true; rm -rf "$work"' EXIT

XDG_DATA_HOME="$work/data" PS3_WINDOW_SIZE=800x600 PS3RECOMP_VK_FULLSCREEN=0 \
  "$launcher" > "$work/game.log" 2>&1 &
game_pid=$!

wait_for() {
  for (( attempt = 0; attempt < 120; attempt++ )); do
    if "$@"; then return 0; fi
    if ! kill -0 "$game_pid" 2>/dev/null; then break; fi
    sleep 1
  done
  cat "$work/game.log" >&2
  return 1
}

find_window() {
  window=$(xdotool search --all --onlyvisible --limit 1 --pid "$game_pid" --name 'Gran Turismo 5')
}

wait_for find_window
wait_for grep -q 'window swapchain 800x600,' "$work/game.log"
xdotool windowsize "$window" 960 640
wait_for grep -q 'window swapchain 960x640,' "$work/game.log"

wmctrl -i -r "$(printf '0x%x' "$window")" -b add,maximized_vert,maximized_horz
is_maximized() {
  local state
  state=$(xprop -id "$window" _NET_WM_STATE)
  [[ $state == *_NET_WM_STATE_MAXIMIZED_VERT* && $state == *_NET_WM_STATE_MAXIMIZED_HORZ* ]]
}
wait_for is_maximized
echo "GT5 Recomp resized its Vulkan swapchain and accepted maximization."
