# shellcheck shell=bash disable=SC2154
# Write the keymap $keymap, a name in Alpine's kbd-bkeymaps, to $out.
bsdtar -xf "$repository"/x86_64/kbd-bkeymaps-*.apk
files=(usr/share/bkeymaps/*/"$keymap".bmap.gz)
if [[ ! -f ${files[0]} ]]; then
  echo "alpine-recovery: keymap not found: $keymap" >&2
  exit 1
fi
zcat "${files[0]}" > "$out"
