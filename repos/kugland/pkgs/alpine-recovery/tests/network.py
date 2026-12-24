import os

from vm import VM

vm = VM(os.environ["IMAGE"])
vm.boot()
assert "10.0.2." not in vm.run("ip -4 addr")
out = vm.run("net-up", 40)
assert "no such user" not in out
assert "10.0.2." in vm.run("ip -4 addr")
vm.run("grep -q nameserver /etc/resolv.conf")
vm.run("ip route | grep -q ^default")
# Running it again starts afresh.
before = vm.run("cat /run/dhcpcd/pid")
vm.run("net-up", 40)
assert vm.run("cat /run/dhcpcd/pid") != before
assert "10.0.2." in vm.run("ip -4 addr")
vm.stop()
