# shellcheck shell=bash disable=SC2154
# Lay $alpineRoot, $ownRoot and $etc over each other, and pack them into $out.
cp -r "$alpineRoot" root
# Files from the store are read-only.
chmod -R u+w root
cp -r "$ownRoot/." root
# -L, because the files in $etc are links to the store.
cp -rL "$etc/." root/etc
chmod -R u+w root

# Here, because the store does not keep these modes.
chmod 700 root/root
chmod 1777 root/tmp

cd root || exit
find . -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
find . -print0 | LC_ALL=C sort -z |
  cpio --null -o -H newc -R 0:0 --reproducible |
  zstd "-$compressionLevel" "-T$NIX_BUILD_CORES" > "$out"
