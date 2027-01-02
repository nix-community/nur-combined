import os

from vm import VM

vm = VM(os.environ["IMAGE"])
# The product name is in one of the aliases that init loads drivers for.
vm.command += ["-smbios", "type=1,product=Bob's 27\" PC"]
# Neither a failure nor a syntax error in the extra commands stops the boot.
vm.boot(warnings=["extra commands failed"])
vm.run("test -e /run/extra-init")
assert "hibernated" in vm.output
assert vm.run("id -u").strip() == "0"
assert vm.run("cat /proc/1/comm").strip() == "init"
# Everything lives in RAM: no disk is mounted.
assert "/dev/vd" not in vm.run("cat /proc/mounts")
vm.run("mountpoint /sys/firmware/efi/efivars")
vm.run("lsmod | grep -q e1000e")
vm.run("echo ok | grep -q ok /dev/stdin && test -d /dev/fd")
vm.run('test -n "$BASH_VERSION"')

# Dead keys use the kernel's own table of accents.
vm.run("chvt 3; (timeout 10 head -n 1 </dev/tty3 >/tmp/typed) & sleep 1")
for key in ["bracket_left", "a", "ret"]:
    vm.monitor(f"sendkey {key}")
typed = vm.run("wait; sleep 1; cat /tmp/typed").strip()
assert typed == "á", f"typed {typed!r}"
vm.stop()
