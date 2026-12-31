#!/bin/sh
# Board::detect_openwrt_router expects these Xiaomi-only probes to be absent.
# Quiet only their diagnostics; retain libuci's stdout and exit status.
if [ "$#" -eq 2 ] && [ "$1" = get ]; then
  case "$2" in
    misc.hardware.displayName|misc.hardware.model)
      exec @uci@ -q "$@"
      ;;
  esac
  @uci@ "$@"
  result=$?
  if [ "$result" -ne 0 ]; then
    printf 'leigod-uci: get failed (status=%s), key=%s\n' "$result" "$2" >&2
  fi
  exit "$result"
fi
# Do not log set/import/batch arguments: they may contain credentials.
exec @uci@ "$@"
