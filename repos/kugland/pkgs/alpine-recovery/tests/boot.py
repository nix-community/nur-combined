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
for tool in ["smartctl", "ddrescue", "ntfsfix"]:
    vm.run(f"{tool} --version")
    assert vm.run(f"command -v {tool}").strip() == f"/opt/static/bin/{tool}"
# A program that a package installs is used instead of the static one, wherever
# it is, and does not overwrite it.
for directory in ["/usr/sbin", "/usr/bin", "/sbin", "/bin"]:
    program = f"{directory}/smartctl"
    vm.run(f"printf '#!/bin/sh\\necho alpine\\n' > {program} && chmod +x {program}")
    assert vm.run("smartctl").strip() == "alpine"
    vm.run(f"rm {program}")
vm.run("smartctl --version")
# A failure in the extra commands does not stop the boot.
vm.run("test -e /run/extra-init")
assert "extra commands failed" in vm.output
vm.run("lsmod | grep -q e1000e")
# gpm forks before it opens the mouse, so its exit status says little. pidof
# would also find a dead process that init has not reaped.
vm.run("ls -l /proc/$(cat /run/gpm.pid)/fd | grep -q /dev/input/mice")
vm.run("test -S /dev/gpmctl")
vm.stop()
