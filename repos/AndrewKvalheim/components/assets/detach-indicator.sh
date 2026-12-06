# shellcheck shell=bash
trap 'exit' INT TERM

readonly attachment_minutes="$1"
readonly detachment_minutes="$2"

indicator() { quickshell --config 'detach-indicator' ipc call indicator "$1"; }
sound() { pw-play --volume '2.0' "$HOME/akorg/project/current/sounds/effects/mouse-click-slow-pitch-up.wav"; }
timer_cancel() { kill -USR2 "$TIMERS_PID"; }
timer_start() { kill -USR1 "$TIMERS_PID"; }

quickshell --config 'detach-indicator' & quickshell_pid="$!"
coproc TIMERS {
  trap 'exit' INT TERM

  <'/dev/null' \
    swayidle \
      timeout "$(( detachment_minutes * 60 ))" 'echo detached' \
        resume 'echo attached' \
    & swayidle_pid="$!"
  trap 'kill "$swayidle_pid"' EXIT

  # shellcheck disable=SC2329
  clear() { [[ ! -v sleep_pid ]] || kill "$sleep_pid" ||:; }
  countdown() { sleep "${attachment_minutes}m" & sleep_pid="$!"; }
  idle() { sleep 'infinity' & sleep_pid="$!"; }
  trap 'clear; countdown' USR1
  trap 'clear; idle' USR2
  countdown
  while true; do
    while ! kill -0 "$sleep_pid"; do sleep '1s'; done
    if wait "$sleep_pid"; then idle; echo 'detach'; fi
  done
}
trap 'kill "$quickshell_pid" "$TIMERS_PID" ||:' EXIT

while read -r event; do
  case "$event" in
    'attached') timer_start;;
    'detach') timer_cancel; indicator enable >'/dev/null';;
    'detached') timer_cancel; [[ "$(indicator disable)" == 'false' ]] || sound;;
    *) echo "Not implemented for: ${event@A}" >&2; exit 1;;
  esac
done <&"${TIMERS[0]}"
