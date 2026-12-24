import os
import subprocess

from vm import VM, blank_disk

ntfs_image = blank_disk(64)
subprocess.run(["mkntfs", "-F", "-Q", ntfs_image], check=True)
exfat_image = blank_disk(64)
subprocess.run(["mkfs.exfat", exfat_image], check=True)

others = {"xfs": blank_disk(320), "f2fs": blank_disk(128)}
for fstype, path in others.items():
    subprocess.run([f"mkfs.{fstype}", "-q", path], check=True)

vm = VM(os.environ["IMAGE"], disks=[blank_disk(512), ntfs_image, exfat_image, *others.values()])
vm.boot()
gpt, ntfs, exfat, *rest = vm.disks
vm.run(r"printf 'label: gpt\nsize=100M,type=U\ntype=L\n' | sfdisk " + gpt)
for part, mkfs, fsck in [
    ("1", "mkfs.vfat", "fsck.vfat -n"),
    ("2", "mkfs.ext4 -q", "e2fsck -fn"),
]:
    dev = f"{gpt}{part}"
    vm.run(f"{mkfs} {dev} && mount {dev} /mnt && echo ok > /mnt/f")
    vm.run(f"umount /mnt && {fsck} {dev} && mount {dev} /mnt")
    assert vm.run("cat /mnt/f").strip() == "ok"
    vm.run("umount /mnt")
blkid = vm.run("blkid")
assert 'TYPE="vfat"' in blkid and 'TYPE="ext4"' in blkid

# NTFS, through the program and through mount.
vm.run(f"ntfs-3g {ntfs} /mnt && echo ok > /mnt/f && umount /mnt")
vm.run(f"mount -t ntfs-3g {ntfs} /mnt")
assert vm.run("cat /mnt/f").strip() == "ok"
vm.run("umount /mnt")

# exFAT, without naming the type.
vm.run(f"mount {exfat} /mnt && echo ok > /mnt/f && umount /mnt && mount {exfat} /mnt")
assert vm.run("cat /mnt/f").strip() == "ok"
assert " /mnt exfat " in vm.run("cat /proc/mounts")
vm.run("umount /mnt")

# These have no tools in the image, but NixOS may be on them.
for fstype, dev in zip(others, rest):
    vm.run(f"mount -t {fstype} {dev} /mnt && echo ok > /mnt/f && umount /mnt")
    vm.run(f"mount -t {fstype} {dev} /mnt && grep -qx ok /mnt/f && umount /mnt")

# A USB disk plugged in after boot shows up by itself.
vm.run("test ! -e /dev/sda")
print(vm.monitor(f"drive_add 0 if=none,format=raw,id=hot,file={blank_disk(64)}"))
print(vm.monitor("device_add usb-storage,id=hotdisk,drive=hot,bus=usb.0"))
vm.run("for i in $(seq 20); do [ -b /dev/sda ] && exit 0; sleep 0.5; done; exit 1")

# Links follow the disk, including when it is pulled out.
vm.run("mkfs.ext4 -q -L data /dev/sda && disk-links")
assert vm.run("readlink -f /dev/disk/by-label/data").strip() == "/dev/sda"
print(vm.monitor("device_del hotdisk"))
vm.run("for i in $(seq 20); do [ -L /dev/disk/by-label/data ] || exit 0; sleep 0.5; done; exit 1")
vm.stop()
