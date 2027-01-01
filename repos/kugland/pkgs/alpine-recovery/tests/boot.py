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
# The keymap's compose table is loaded too, so its dead keys work.
vm.run("chvt 3; (timeout 10 head -n 1 </dev/tty3 >/tmp/typed) & sleep 1")
for key in ["bracket_left", "a", "ret"]:
    vm.monitor(f"sendkey {key}")
typed = vm.run("wait; sleep 1; cat /tmp/typed").strip()
assert typed == "ă", f"typed {typed!r}"
vm.run("echo ok | grep -q ok /dev/stdin && test -d /dev/fd")
vm.run('test -n "$BASH_VERSION"')
# A failure in the extra commands does not stop the boot.
vm.run("test -e /run/extra-init")
assert "extra commands failed" in vm.output
vm.run("lsmod | grep -q e1000e")
vm.stop()
