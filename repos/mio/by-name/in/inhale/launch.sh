#!/bin/sh
set -eu

game=@game@
data="${XDG_DATA_HOME:-$HOME/.local/share}/inhale"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/inhale"
package="${game%/share/inhale}"
runtime="$cache/${package##*/}"
mkdir -p "$data" "$runtime"

for asset in "$game"/*; do
    ln -sfnT "$asset" "$runtime/${asset##*/}"
done

export INHALE_GAME_DIR="$runtime"
exec "$game/inhale" --user "$data" "$@"
