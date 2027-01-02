# shellcheck shell=bash disable=SC2154
# Write the console font $font, a name in $fonts or a path, to $out.
for file in "$font" "$fonts/$font"{,.psfu,.psf}{,.gz}; do
  if [[ -f $file ]]; then
    zcat -f "$file" > "$out"
    exit
  fi
done
echo "alpine-recovery: font not found: $font" >&2
exit 1
