import os
import subprocess

import pexpect
from vm import VM, make_secure_vars

secure_vars = make_secure_vars()
os.makedirs("esp")
subprocess.run([os.environ["INSTALLER"], os.environ["IMAGE"], "esp", "db.key", "db.pem"], check=True)

signed = VM("esp/EFI/Linux/alpine-recovery.efi", secure_vars=secure_vars)
signed.boot()
state = signed.run("cat /sys/firmware/efi/efivars/SecureBoot-* | od -An -t u1")
# Four bytes of attributes, then the value.
assert state.split()[4:] == ["1"]
signed.run("lsmod | grep -q ^btrfs && lsmod | grep -q ^dm_crypt")
signed.stop()

# The same image without a signature must not reach a shell.
unsigned = VM(os.environ["IMAGE"], secure_vars=secure_vars)
try:
    unsigned.boot(timeout=15)
except (pexpect.TIMEOUT, pexpect.EOF):
    pass
else:
    raise AssertionError("the unsigned image booted")
# The firmware can take longer while other checks run, so wait for its error.
# This also searches the output so far.
unsigned.child.expect("Access Denied|Security Violation", timeout=60)
assert "Linux version" not in unsigned.output + unsigned.child.before
unsigned.stop()
