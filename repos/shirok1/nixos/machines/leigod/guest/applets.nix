{ runCommand, busybox }:

runCommand "leigod-busybox-applets-${busybox.version}" { } ''
  mkdir -p $out/bin
  # The guest copies this whole tree to tmpfs. Keep applet links local.
  cp ${busybox}/bin/busybox $out/bin/busybox
  for applet in sh ping grep awk sed cut xargs pidof kill killall \
    uname cat echo printf sleep dirname basename readlink realpath stat \
    find sort head tail wc tr uniq tee date touch mkdir rmdir install \
    cp mv rm chmod chown ln tar gzip gunzip zcat; do
    ln -s busybox $out/bin/$applet
  done
''
