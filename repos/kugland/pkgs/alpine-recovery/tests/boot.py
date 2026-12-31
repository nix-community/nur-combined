import os

from vm import VM

vm = VM(os.environ["IMAGE"])
vm.boot()
assert "hibernated" in vm.output
assert vm.run("id -u").strip() == "0"
assert vm.run("cat /proc/1/comm").strip() == "init"
# Everything lives in RAM: no disk is mounted.
assert "/dev/vd" not in vm.run("cat /proc/mounts")
vm.run("mountpoint /sys/firmware/efi/efivars")
vm.run("test -e /run/keymap-loaded")
vm.run("test -e /run/font-loaded")
vm.run("echo ok | grep -q ok /dev/stdin && test -d /dev/fd")
vm.run('test -n "$BASH_VERSION"')
# A failure in the extra commands does not stop the boot.
vm.run("test -e /run/extra-init")
assert "extra commands failed" in vm.output
vm.run("lsmod | grep -q e1000e")
vm.stop()
