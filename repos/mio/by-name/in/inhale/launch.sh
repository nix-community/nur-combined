#!/bin/sh
set -eu

game=@game@
data="${XDG_DATA_HOME:-$HOME/.local/share}/inhale"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/inhale"
package="${game%/share/inhale}"
runtime="$cache/${package##*/}"
profile="$runtime/profile"
mkdir -p "$data" "$runtime" "$profile"

for asset in "$game"/*; do
    ln -sfnT "$asset" "$runtime/${asset##*/}"
done

export INHALE_PROFILE="$profile"
export INHALE_GAME_DIR="$runtime"
exec inhale-builder game "$game/inhale-game" --user "$data" "$@"
