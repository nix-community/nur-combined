# shellcheck shell=bash
# Unpack $image, and look for what it was asked to have.
fail() {
  echo "FAIL: $*" >&2
  exit 1
}

objcopy -O binary --dump-section .initrd=initrd --dump-section .ucode=ucode \
  "$image/alpine-recovery.efi" /dev/null
mkdir root
zstd -dc initrd | (cd root && cpio -idm --quiet --no-absolute-filenames)

test -x root/usr/bin/tmux || fail "package"
modprobe -d "$PWD/root" -S "$(ls root/lib/modules)" --show-depends raid1 || fail "module"

# A link becomes a file, since its target may not match the pattern.
firmware=root/lib/firmware/vendor
[[ -f $firmware/b.bin && ! -L $firmware/b.bin && $(<$firmware/b.bin) == one ]] || fail "firmware"
[[ ! -e $firmware/other.fw ]] || fail "firmware that was not asked for"

cmp "$fontFile" root/etc/font.psf || fail "font"
grep '"XkbLayout" "br"' root/etc/X11/xorg.conf.d/00-keyboard.conf || fail "X layout"
for vendor in GenuineIntel AuthenticAMD; do
  grep -q "kernel/x86/microcode/$vendor.bin" ucode || fail "microcode of $vendor"
done
touch "$out"
