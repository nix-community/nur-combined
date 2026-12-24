import os

from vm import VM

# The link is up, but no DHCP server answers.
vm = VM(os.environ["IMAGE"], netdev="isolated")
vm.boot()
status, out = vm.run_status("net-up", 30)
assert status != 0 and "no DHCP answer" in out
vm.stop()
