import os
import re
import subprocess

import pexpect
from vm import VM

subprocess.run(
    "openssl req -new -x509 -newkey rsa:2048 -nodes -subj /CN=test/ -days 30"
    " -keyout db.key -out db.pem", shell=True, check=True,
)
subprocess.run([
    "virt-fw-vars", "--input", os.environ["OVMF_VARS"], "--output", "vars.fd", "--secure-boot",
    "--set-pk", GUID := "a2f3e9c4-5d0b-4e7e-9c55-3f1f0c1d2b6a", "db.pem",
    "--add-kek", GUID, "db.pem", "--add-db", GUID, "db.pem",
], check=True)
os.makedirs("esp")
subprocess.run([os.environ["INSTALLER"], os.environ["IMAGE"], "esp", "db.key", "db.pem"], check=True)

signed = VM("esp/EFI/Linux/alpine-recovery.efi", secure_vars="vars.fd")
signed.boot()
state = signed.run("cat /sys/firmware/efi/efivars/SecureBoot-* | od -An -t u1")
# Four bytes of attributes, then the value.
assert state.split()[4:] == ["1"]
signed.run("lsmod | grep -q ^btrfs && lsmod | grep -q ^dm_crypt")
signed.stop()

# The same image without a signature must not reach a shell.
unsigned = VM(os.environ["IMAGE"], secure_vars="vars.fd")
try:
    unsigned.boot(timeout=15)
except (pexpect.TIMEOUT, pexpect.EOF):
    pass
else:
    raise AssertionError("the unsigned image booted")
assert re.search("Access Denied|Security Violation", unsigned.output), "no firmware error"
assert "Linux version" not in unsigned.output
unsigned.stop()
