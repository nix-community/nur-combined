#!/bin/sh
case "$*" in
  # Five fields, with up to 2048 columns in pipes (native non-desktop ps w: 132).
  ""|w|ww) exec /bin/busybox ps -o pid,user,vsz,stat,args ;;
  *) exec @ps@ "$@" ;;
esac
