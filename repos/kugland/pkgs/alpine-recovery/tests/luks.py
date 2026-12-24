import os

from vm import VM, blank_disk

vm = VM(os.environ["IMAGE"], disks=[blank_disk(512)])
vm.boot()
disk = vm.disks[0]
vm.run(f"echo -n secret | cryptsetup luksFormat --type luks2 -q {disk} -", 90)
vm.run(f"echo -n secret | cryptsetup open {disk} c --key-file -", 60)
vm.run("mkfs.btrfs -q /dev/mapper/c && mount /dev/mapper/c /mnt")
vm.run("btrfs subvolume create /mnt/@root && echo ok > /mnt/@root/f && umount /mnt")
vm.run("mount -o subvol=@root,compress=zstd /dev/mapper/c /mnt")
assert vm.run("cat /mnt/f").strip() == "ok"
vm.run("umount /mnt && btrfs check /dev/mapper/c && cryptsetup close c")
status, _ = vm.run_status(f"echo -n wrong | cryptsetup open {disk} c --key-file -", 60)
assert status != 0
vm.stop()
