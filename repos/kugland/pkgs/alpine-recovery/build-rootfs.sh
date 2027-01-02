# shellcheck shell=bash disable=SC2154
# Make Alpine's tree in $out/root without being root, and put the kernel next to it.
root=$out/root
keys=$PWD/keys/etc/apk/keys

fail() {
  echo "alpine-recovery: $*" >&2
  exit 1
}

install_packages() {
  apk extract --allow-untrusted --destination keys "$repository"/x86_64/alpine-keys-*.apk
  apk add --usermode --no-scripts --no-network --no-cache --arch x86_64 \
    --keys-dir "$keys" --repository "$repository" --initdb --root "$root" \
    "${alpinePackages[@]}"
  rm "$root/var/log/apk.log"
}

# BusyBox's install script would do this.
link_applets() {
  local applet target
  while read -r applet; do
    target=$root/$applet
    if [[ ! -e $target && ! -L $target ]]; then
      mkdir -p "${target%/*}"
      ln -s /bin/busybox "$target"
    fi
  done < "$root/etc/busybox-paths.d/busybox"
}

adjust_files() {
  sed -i '/^root:/s|/bin/sh$|/bin/bash|' "$root/etc/passwd"
  # dhcpcd's install script would add its user.
  echo 'dhcpcd:x:100:101:dhcpcd:/var/lib/dhcpcd:/sbin/nologin' >> "$root/etc/passwd"
  echo 'dhcpcd:x:101:dhcpcd' >> "$root/etc/group"
  rm "$root/etc/fstab"
  mkdir -p "$root"/{dev,proc,sys,run,mnt,root,tmp,var/lib/dhcpcd}
  # gpm exits if it cannot write its PID file here.
  ln -s /run "$root/var/run"
}

# Installing linux-lts would pull in all firmware and an initramfs generator.
unpack_kernel() {
  apk extract --keys-dir "$keys" --destination kernel \
    "$repository"/x86_64/{linux-lts-[0-9],linux-firmware-rtl_nic-}*.apk
  cp kernel/boot/vmlinuz-lts "$out/vmlinuz"
}

copy_firmware() (
  firmware=$root/lib/firmware
  mkdir -p "$firmware"
  find kernel/lib/firmware/rtl_nic -name '*.zst' -exec zstd -q -d --rm {} +
  cp -r kernel/lib/firmware/rtl_nic "$firmware"
  cp "$regulatoryDb"{,.p7s} "$firmware"

  cd "$linuxFirmware" || exit
  # Without IFS, patterns are not split at spaces.
  IFS=
  for pattern in "${firmwarePatterns[@]}"; do
    # shellcheck disable=SC2206
    files=($pattern)
    [[ -e ${files[0]} ]] || fail "no firmware matches: $pattern"
    # -L, because links often point to files outside the pattern.
    cp -rL --no-preserve=mode --parents -- "${files[@]}" "$firmware"
  done
)

copy_modules() {
  local version module
  version=$(basename kernel/lib/modules/*)
  # depmod complains about this link, which points to /boot.
  rm "kernel/lib/modules/$version/vmlinuz"
  # nixpkgs' kmod has no zlib, and skips .ko.gz files without an error.
  find kernel -name '*.ko.gz' -exec gunzip {} +
  depmod -b kernel "$version"

  for module in "${kernelModules[@]}"; do
    modprobe -d kernel -S "$version" --show-depends "$module" >> depends ||
      fail "unknown kernel module: $module"
  done
  sed -n 's|^insmod .*\(lib/modules/[^ ]*\).*|\1|p' depends | sort -u > files
  (cd kernel && xargs cp --parents -t "$root") < files
  cp "kernel/lib/modules/$version"/modules.{builtin,builtin.modinfo,order} "$root/lib/modules/$version"
  depmod -b "$root" "$version"
}

mkdir -p keys kernel "$root"
install_packages
link_applets
adjust_files
unpack_kernel
copy_firmware
copy_modules
