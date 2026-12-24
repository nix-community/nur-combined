import os

from vm import VM

# Extra commands that the shell cannot even parse do not stop the boot.
vm = VM(os.environ["IMAGE"])
vm.boot()
assert "extra commands failed" in vm.output
# This image has no font either, which is not a problem worth a warning.
vm.run("test ! -e /run/font-loaded")
assert "cannot load the font" not in vm.output
vm.stop()
