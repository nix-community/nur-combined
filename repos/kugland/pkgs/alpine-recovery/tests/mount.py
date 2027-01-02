import os
import shutil

from vm import VM, blank_disk

# The disk data in the test image refers to these.
BOOT, SWAP = (os.environ[f"{name}_PARTUUID"] for name in ("BOOT", "SWAP"))
HOME_LABEL = os.environ["HOME_PARTLABEL"]
ROOT_FS, HOME_FS = (os.environ[f"{name}_FS_UUID"] for name in ("ROOT", "HOME"))
MOUNTED = "grep -c ' /mnt' /proc/mounts"
DISKS = "/etc/recovery-disks.sh"

shutil.copyfile(os.environ["NIXOS_DISK"], "nixos.img")
vm = VM(os.environ["IMAGE"], disks=["nixos.img", blank_disk(512), blank_disk(512)])
vm.boot()
_, disk, spare = vm.disks

vm.run(
    r"printf 'label: gpt\n"
    rf"size=64M,type=U,uuid={BOOT}\nsize=300M,name=\"{HOME_LABEL}\"\nuuid={SWAP}\n' | sfdisk {disk}"
)
vm.run(f"mkfs.vfat {disk}1")
# A cheap key derivation keeps the check fast.
kdf = "--pbkdf pbkdf2 --pbkdf-force-iterations 1000"
for part, name in [("2", "home"), ("3", "swap")]:
    vm.run(f"echo -n secret | cryptsetup luksFormat {kdf} -q {disk}{part} -", 90)
    vm.run(f"echo -n secret | cryptsetup open {disk}{part} {name} --key-file -", 60)
vm.run(f"mkfs.btrfs -q -U {HOME_FS} /dev/mapper/home && mkswap /dev/mapper/swap")
vm.run("mount /dev/mapper/home /mnt && echo ok > /mnt/f && umount /mnt")
swap_id = vm.run("blkid /dev/mapper/swap").split(":", 1)[1]
# What hibernating leaves in the swap.
vm.run("printf 'S1SUSPEND\\0' | dd of=/dev/mapper/swap bs=1 seek=4086 conv=notrunc")
vm.run("cryptsetup close home && cryptsetup close swap")

# Mounting over the running system is refused, however it is spelled.
for target in ["/", "//", "/mnt/.."]:
    status, out = vm.run_status(f"nixos-mount {target}")
    assert status == 1 and "over the recovery system" in out, out

# Anything already mounted there is left alone.
vm.run("mount -t tmpfs other /mnt")
status, out = vm.run_status("nixos-mount </dev/null")
assert status == 1 and "already mounted at /mnt" in out, out
assert vm.run_status(MOUNTED)[1].strip() == "1"
vm.run("umount /mnt")

# Discarding a saved session unlocks only the swap, and mounts nothing.
SIGNATURE = "dd if=/dev/mapper/crypt-swap bs=1 skip=4086 count=10 2>/dev/null"
status, out = vm.run_status(r"printf 'secret\n' | discard-hibernation", 60)
assert status == 0 and "Discarded the saved session" in out, out
assert "crypt-swap" in out and "crypt-home" not in out, out
assert vm.run(SIGNATURE).strip() == "SWAPSPACE2"
assert vm.run("blkid /dev/mapper/crypt-swap").split(":", 1)[1] == swap_id
assert vm.run_status(MOUNTED)[1].strip() == "0"
# Without one, or on something else, nothing is written.
assert "No saved session" in vm.run("discard-hibernation")
status, out = vm.run_status(f"discard-hibernation {disk}2")
assert status == 1 and "not a swap area" in out, out
vm.run("cryptsetup close crypt-swap")

# Mounting does not unlock anything. What is not encrypted gets mounted.
status, out = vm.run_status("nixos-mount </dev/null")
assert status == 1 and "Password" not in out, out
assert "cannot mount /my files" in out and "run nixos-unlock first" in out, out
assert vm.run(MOUNTED).strip() == "2"
vm.run("test ! -e /dev/mapper/crypt-home && umount /mnt/boot /mnt")

# Without the root, nothing is mounted.
vm.run(
    f"sed 's|/dev/disk/by-uuid/{ROOT_FS}|/dev/mapper/crypt-home|' {DISKS} > /tmp/disks.sh"
)
vm.run(f"mount --bind /tmp/disks.sh {DISKS}")
status, out = vm.run_status("nixos-mount")
assert status == 1 and "run nixos-unlock first" in out, out
assert vm.run_status(MOUNTED)[1].strip() == "0"
vm.run(f"umount {DISKS}")

# Skipping a password leaves the volume locked, and says so.
status, out = vm.run_status(r"printf '\n\n' | nixos-unlock")
assert status == 1 and out.count("still locked") == 2, out

# One wrong password, then one that opens both disks. Nothing is mounted.
status, out = vm.run_status(r"printf 'wrong\nsecret\n' | nixos-unlock", 90)
assert status == 0 and "warning" not in out, out
assert out.count("Password for") == 2, out
vm.run("test -b /dev/mapper/crypt-home -a -b /dev/mapper/crypt-swap")
assert vm.run_status(MOUNTED)[1].strip() == "0"
# Running it again is harmless.
out = vm.run("nixos-unlock </dev/null")
assert out.count("already unlocked") == 2 and "Password" not in out, out

# What is not a disk is reported and never mounted, and the rest is mounted.
others = (
    "mount_points+=(/tmp /srv) mount_devices+=(tmpfs /etc) mount_types+=(tmpfs none)"
)
others += " mount_options+=(size=1M bind)"
vm.run(
    f"(cat {DISKS}; echo; echo '{others}') > /tmp/disks.sh && mount --bind /tmp/disks.sh {DISKS}"
)
status, out = vm.run_status("nixos-mount")
assert status == 1 and out.count("warning") == 2, out
assert "cannot mount /tmp from tmpfs" in out and "cannot mount /srv from /etc" in out, (
    out
)
assert vm.run(MOUNTED).strip() == "3"
vm.run(f"umount '/mnt/my files' /mnt/boot /mnt {DISKS}")

# Mounting does not enter the system, which would activate it.
out = vm.run("echo exit 7 | nixos-mount")
assert "warning" not in out, out
vm.run("test ! -e /mnt/activated")

links = f"test -b /dev/disk/by-partuuid/{BOOT} -a -b /dev/disk/by-uuid/{HOME_FS}"
links += rf' -a -b "/dev/disk/by-partlabel/{HOME_LABEL.replace(" ", r"\x20")}"'
script = f'cat "/my files/f"; {links} && echo links; cat /proc/mounts; exit 7'
status, out = vm.run_status(f"echo '{script}' | nixos-chroot", 90)
assert status == 7, out
assert {"ok", "links"} <= set(out.splitlines()) and "warning" not in out, out
assert "vfat" in out and "fmask=0077" in out, out

# Mounting again is refused, since the system is still mounted.
status, out = vm.run_status("nixos-mount")
assert status == 1 and "nixos-chroot /mnt" in out, out

# A btrfs on two disks, which the kernel does not know yet, as after booting.
vm.run(f"btrfs device add {spare} '/mnt/my files'")
vm.run("umount /mnt/boot '/mnt/my files' /mnt && btrfs device scan --forget")

# Another mount point.
vm.run("nixos-mount /media/nixos/")
mounts = vm.run("cat /proc/mounts")
assert " /media/nixos " in mounts and r" /media/nixos/my\040files " in mounts, mounts
assert vm.run_status(MOUNTED)[1].strip() == "0"
vm.stop()
