#!@shell@
set -eu

case "${1:-}" in
  firmware)
    echo "The package provides the PS3 firmware." >&2
    exit 2
    ;;
  add-game|updates|prepare)
    if [ "@hasGame@" = yes ]; then
      echo "The package provides the prepared Gran Turismo 6 game." >&2
      exit 2
    fi
    ;;
esac

data=$("@realpath@" -m -- "${GT6L_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/gt6-launcher}")
umask 077
mkdir -p -- "$data" "$data.overlay-work"
exec 9>"$data.overlay-lock"
if ! "@flock@" -n 9; then
  echo "Gran Turismo 6 is already using $data." >&2
  exit 1
fi

# Bind the store tree as the lower layer and persist only writes in user data.
export GT6L_HOME="$data"
exec "@bwrap@" --bind / / --sync-fd 9 \
  --overlay-src "@out@/share/gran-turismo-6-pc/seed" \
  --overlay "$data" "$data.overlay-work" "$data" \
  -- "@out@/libexec/gt6-launcher" "$@"
