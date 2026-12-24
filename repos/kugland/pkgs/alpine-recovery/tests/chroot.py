import os
import shutil

from vm import VM, blank_disk

shutil.copyfile(os.environ["NIXOS_DISK"], "nixos.img")
vm = VM(os.environ["IMAGE"], disks=["nixos.img", blank_disk(64)])
vm.boot()
nixos, blank = vm.disks

# Not a NixOS system: refuse, and leave nothing mounted.
status, out = vm.run_status("nixos-chroot /tmp")
assert status != 0 and "no NixOS system" in out
status, out = vm.run_status("nixos-chroot")
assert status != 0 and "no NixOS system" in out
mounts = vm.run("cat /proc/mounts")
assert "/tmp" not in mounts and "/mnt" not in mounts

vm.run(f"mount {nixos} /mnt && echo nameserver 192.0.2.1 > /etc/resolv.conf")
out = vm.run(
    f"echo 'echo remote=$NIX_REMOTE; cat /etc/resolv.conf; test -b {nixos} && echo dev;"
    " test -d /sys/firmware/efi/efivars && echo efi' | nixos-chroot"
)
for expected in ["remote=local", "nameserver 192.0.2.1", "dev", "efi"]:
    assert expected in out.splitlines(), expected
vm.run("test -e /mnt/activated")
status, _ = vm.run_status("echo exit 7 | nixos-chroot /mnt")
assert status == 7

# The kernel can still load modules by itself: FAT needs nls_ascii, so unload
# it first.
vm.run("modprobe -r nls_ascii && ! grep -q nls_ascii /proc/modules")
vm.run(f"mkfs.vfat {blank}")
vm.run(f"mkdir /tmp/esp && mount {blank} /tmp/esp && umount /tmp/esp")

# Only the user's own mount remains, so the disk can be unmounted.
assert "/mnt/" not in vm.run("cat /proc/mounts")
vm.run("umount /mnt")

# A failing activation still gives a shell. A plain resolv.conf is covered,
# not overwritten.
vm.run(f"mount {nixos} /mnt && touch /mnt/fail-activation")
vm.run("rm /mnt/etc/resolv.conf && echo original > /mnt/etc/resolv.conf")
out = vm.run("echo 'cat /etc/resolv.conf' | nixos-chroot /mnt")
assert "warning" in out and "nameserver 192.0.2.1" in out
assert vm.run("cat /mnt/etc/resolv.conf").strip() == "original"
vm.run("umount /mnt")
vm.stop()
