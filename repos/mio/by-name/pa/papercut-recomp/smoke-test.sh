#!/usr/bin/env bash
# Run against the installed launcher on a host with a Vulkan device.
set -euo pipefail

launcher=${1:?Usage: smoke-test.sh /path/to/bin/papercut-recomp}
work=$(mktemp -d)
log="$work/papercut.log"
cleanup() {
    status=$?
    if (( status != 0 )) && [[ -f "$log" ]]; then
        tail -n 100 "$log" >&2
    fi
    find "$work" -depth -delete
}
trap cleanup EXIT

export PAPERCUT_DATA_ROOT="$work"
export PAPERCUT_INI="$work/papercut.ini"
export PAPERCUT_SAVE_DIR="$work/save"
export PAPERCUT_CACHE_DIR="$work/cache"
export PAPERCUT_NVN_UI=1
export PAPERCUT_VK_HEADLESS=1
export SDL_VIDEODRIVER=dummy
export PAPERCUT_NO_AUDIO=1
export PAPERCUT_FRAME_LOG=1

status=0
timeout -k 5 12 "$launcher" --play || status=$?
test "$status" -eq 124
grep -F 'call nn::aoc::detail::InitializeForHipc' "$log"
grep -F 'GetService aoc:u' "$log"
grep -F 'mounted AOC index' "$log"
grep -F '[vk] selected GPU' "$log"
grep -F 'opened save data filesystem' "$log"
awk '/^\[ft\]/ { frames = $3 + 1 } END {
    if (frames < 100) exit 1
    printf "Rendered %d frames\n", frames
}' "$log"
test ! -e "$work/extracted"
test ! -e "$work/pcgame.so"
! grep -E 'FATAL:|\[fault\]' "$log"
