import os

from vm import VM

# Cable unplugged: give up in time, with a clear message.
vm = VM(os.environ["IMAGE"])
vm.boot()
vm.monitor("set_link net0 off")
status, out = vm.run_status("net-up", 30)
assert status != 0 and "no wired connection" in out
vm.stop()

# No card at all.
vm = VM(os.environ["IMAGE"], netdev=False)
vm.boot()
status, out = vm.run_status("net-up", 30)
assert status != 0 and "no wired connection" in out
for command in ["gparted-up", "gpm-up"]:
    status, out = vm.run_status(command, 30)
    assert status != 0 and "no wired connection" in out
vm.stop()
