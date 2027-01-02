import os

from vm import VM

# Cable unplugged: give up in time, with a clear message.
vm = VM(os.environ["IMAGE"])
vm.boot()
vm.monitor("set_link net0 off")
for command in ["net-up", "gparted-up", "gpm-up"]:
    status, out = vm.run_status(command, 30)
    assert status != 0 and "no wired connection" in out, out
assert "10.0.2." not in vm.run("ip -4 addr")

vm.monitor("set_link net0 on")
out = vm.run("net-up", 40)
assert "no such user" not in out, out
assert "10.0.2." in vm.run("ip -4 addr")
vm.run("grep -q nameserver /etc/resolv.conf")
vm.run("ip route | grep -q ^default")
# Running it again starts afresh.
before = vm.run("cat /run/dhcpcd/pid")
vm.run("net-up", 40)
assert vm.run("cat /run/dhcpcd/pid") != before
assert "10.0.2." in vm.run("ip -4 addr")
vm.stop()

# The link is up, but no DHCP server answers.
vm = VM(os.environ["IMAGE"], netdev="isolated")
vm.boot()
status, out = vm.run_status("net-up", 30)
assert status != 0 and "no DHCP answer" in out, out
vm.stop()
