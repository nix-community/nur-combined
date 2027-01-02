import os
import subprocess

from vm import VM, blank_disk

exfat_image = blank_disk(64)
subprocess.run(["mkfs.exfat", exfat_image], check=True)
ntfs_image = blank_disk(64)
subprocess.run(["mkntfs", "-F", "-Q", ntfs_image], check=True)

others = {"xfs": blank_disk(320), "f2fs": blank_disk(128)}
for fstype, path in others.items():
    subprocess.run([f"mkfs.{fstype}", "-q", path], check=True)

vm = VM(
    os.environ["IMAGE"],
    disks=[blank_disk(512), blank_disk(512), exfat_image, ntfs_image, *others.values()],
)
vm.boot()

# An image without a host says that it knows no disks.
for command, message in [
    ("nixos-unlock", "knows no LUKS volumes"),
    ("nixos-mount", "does not know the machine's disks"),
    ("discard-hibernation", "does not know the machine's swap"),
]:
    status, out = vm.run_status(command)
    assert status == 1 and message in out and len(out.splitlines()) == 1, out

gpt, luks, exfat, ntfs, *rest = vm.disks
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

# Swap, the way GParted resizes and relabels it. BusyBox's mkswap has no -U.
swap, swap_uuid = f"{gpt}2", "66666666-6666-4666-8666-666666666666"
vm.run(f"mkswap -L old -U {swap_uuid} {swap} && swaplabel -L new {swap}")
label = vm.run(f"swaplabel {swap}")
assert "new" in label and swap_uuid in label, label
vm.run(f"swapon {swap} && swapoff {swap}")

# GParted tells FAT16 from FAT32 by SEC_TYPE, and reads labels like this.
# BusyBox's blkid does neither.
vm.run(f"mkfs.fat -F 16 -n SIXTEEN {gpt}1")
assert 'SEC_TYPE="msdos"' in vm.run(f"blkid {gpt}1")
assert vm.run(f"blkid -o value -s LABEL {gpt}1").strip() == "SIXTEEN"

# LVM by hand.
vm.run(f"pvcreate -ff -y {gpt}2 && vgcreate vg {gpt}2 && lvcreate -y -L 100M -n lv vg")
vm.run(
    "mkfs.ext4 -q /dev/vg/lv && mount /dev/vg/lv /mnt && echo ok > /mnt/f && umount /mnt"
)
vm.run("vgchange -an vg && test ! -e /dev/vg/lv && vgchange -ay vg")
vm.run("mount /dev/vg/lv /mnt && grep -qx ok /mnt/f && umount /mnt && vgchange -an vg")

# exFAT and NTFS, without naming the type.
for fstype, dev in [("exfat", exfat), ("ntfs", ntfs)]:
    vm.run(f"mount {dev} /mnt && echo ok > /mnt/f && umount /mnt && mount {dev} /mnt")
    assert vm.run("cat /mnt/f").strip() == "ok"
    assert f" /mnt {fstype} " in vm.run("cat /proc/mounts")
    vm.run("umount /mnt")

# These have no tools in the image, but NixOS may be on them.
for fstype, dev in zip(others, rest, strict=True):
    vm.run(f"mount -t {fstype} {dev} /mnt && echo ok > /mnt/f && umount /mnt")
    vm.run(f"mount -t {fstype} {dev} /mnt && grep -qx ok /mnt/f && umount /mnt")

# btrfs in LUKS.
vm.run(f"echo -n secret | cryptsetup luksFormat --type luks2 -q {luks} -", 90)
vm.run(f"echo -n secret | cryptsetup open {luks} c --key-file -", 60)
vm.run("mkfs.btrfs -q /dev/mapper/c && mount /dev/mapper/c /mnt")
vm.run("btrfs subvolume create /mnt/@root && echo ok > /mnt/@root/f && umount /mnt")
vm.run("mount -o subvol=@root,compress=zstd /dev/mapper/c /mnt")
assert vm.run("cat /mnt/f").strip() == "ok"
vm.run("umount /mnt && btrfs check /dev/mapper/c && cryptsetup close c")
status, _ = vm.run_status(f"echo -n wrong | cryptsetup open {luks} c --key-file -", 60)
assert status != 0


def plug(name, disk):
    """Plug in a USB disk, which becomes /dev/sda."""
    print(vm.monitor(f"drive_add 0 if=none,format=raw,id={name}-drive,file={disk}"))
    print(vm.monitor(f"device_add usb-storage,id={name},drive={name}-drive,bus=usb.0"))


def wait_until(condition):
    vm.run(f"for i in $(seq 20); do {condition} && exit 0; sleep 0.5; done; exit 1")


# A USB disk plugged in after boot shows up by itself.
vm.run("test ! -e /dev/sda")
plug("first", blank_disk(64))
wait_until("test -b /dev/sda")

# Names are encoded as udev does, and formatting again leaves no old link.
vm.run("mkfs.ext4 -q -L 'my data' /dev/sda && disk-links")
assert vm.run(r"readlink -f '/dev/disk/by-label/my\x20data'").strip() == "/dev/sda"
vm.run("mkfs.ext4 -q -F -L first /dev/sda && disk-links")
assert vm.run("ls /dev/disk/by-label | grep -e data -e first").split() == ["first"]

# Another disk that gets the same device name does not inherit the link.
second = blank_disk(64)
subprocess.run(["mkfs.vfat", "-n", "SECOND", second], check=True)
print(vm.monitor("device_del first"))
wait_until("test ! -e /dev/sda")
plug("second", second)
wait_until("test /dev/disk/by-label/SECOND -ef /dev/sda")
vm.run("test ! -L /dev/disk/by-label/first")
vm.stop()
