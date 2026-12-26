#!@runtimeShell@
# Launch an RPG Maker XP/VX/VX Ace game directory with mkxp-z.
#
# mkxp-z reads mkxp.json from the current directory. If the game directory
# already ships one, it is used as is. Otherwise a config with sensible
# defaults (Win32API shim, General MIDI soundfont) is generated in a temporary
# directory, so the game directory itself is never modified.
#
# Per-game overrides can also be placed in mkxp-z's user config, see
# https://github.com/mkxp-z/mkxp-z/blob/dev/mkxp.json
set -euo pipefail

if [ $# -lt 1 ] || [ "$1" = "-h" ] || [ "$1" = "--help" ]; then
  echo "usage: mkxp-z-run GAME_DIRECTORY [mkxp-z arguments...]" >&2
  exit 1
fi

gamedir=$(cd "$1" && pwd)
shift

if [ -e "$gamedir/mkxp.json" ]; then
  cd "$gamedir"
  exec @out@/bin/mkxp-z "$@"
fi

confdir=$(mktemp -d "${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/mkxp-z-run.XXXXXX")
trap 'rm -rf "$confdir"' EXIT

# mkxp-z guesses the config file's encoding with uchardet, which mangles
# non-ASCII game paths (e.g. "Feuergrün"). Keep the config ASCII-only by
# pointing it at a symlink.
ln -s "$gamedir" "$confdir/game"

# On Windows, games expect fonts shipped in their root directory to be
# installed system-wide. mkxp-z only loads fonts from a "Fonts" folder, so
# expose them through an extra RTP mount.
mkdir -p "$confdir/rtp/Fonts"
shopt -s nullglob nocaseglob
for font in "$gamedir"/*.ttf "$gamedir"/*.otf "$gamedir"/*.ttc; do
  ln -s "$font" "$confdir/rtp/Fonts/$(basename "$font" | tr -c 'A-Za-z0-9._\n-' '_')"
done
shopt -u nullglob nocaseglob

cat > "$confdir/mkxp.json" <<EOF
{
  "gameFolder": "$confdir/game",
  "RTP": ["$confdir/rtp"],
  "preloadScript": ["@out@/lib/mkxp-z/scripts/preload/win32_wrap.rb"],
  "midiSoundFont": "@soundfont@"
}
EOF

cd "$confdir"
# no exec: the trap has to clean up the temporary config afterwards
@out@/bin/mkxp-z "$@"
