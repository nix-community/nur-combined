import functools
import http.server
import os
import shutil
import tarfile
import tempfile
import threading

from vm import VM

# "signed" has the packages the image was built from. "unsigned" has the same
# ones, but its index has lost its signature.
www = tempfile.mkdtemp()
os.symlink(os.environ["APKS"], f"{www}/signed")
os.symlink(os.environ["GPM"], f"{www}/gpm")
shutil.copytree(os.environ["APKS"], f"{www}/unsigned", copy_function=os.symlink)
os.chmod(f"{www}/unsigned/x86_64", 0o755)
index = f"{www}/unsigned/x86_64/APKINDEX.tar.gz"
with tarfile.open(index) as old:
    members = [
        (m, old.extractfile(m).read()) for m in old if not m.name.startswith(".SIGN.")
    ]
os.unlink(index)
with tarfile.open(index, "w:gz") as new:
    for member, data in members:
        member.pax_headers = {}
        with tempfile.TemporaryFile() as f:
            f.write(data)
            f.seek(0)
            new.addfile(member, f)

handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=www)
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
url = f"http://10.0.2.2:{server.server_port}"

vm = VM(os.environ["IMAGE"])
vm.boot()

repositories = vm.run("cat /etc/apk/repositories").split()
branch = os.environ["BRANCH"]
assert repositories == [
    f"https://dl-cdn.alpinelinux.org/alpine/v{branch}/{name}"
    for name in ("main", "community")
], repositories

# The database knows the packages in the image, so one can be removed. The
# builder has no internet access, so put it back from the local server.
vm.run("net-up", 40)
vm.run("apk del nano")
assert vm.run_status("command -v nano")[0] != 0

vm.run(f"echo {url}/unsigned > /etc/apk/repositories")
status, out = vm.run_status("apk add nano", 60)
assert status != 0 and "UNTRUSTED" in out, out
assert vm.run_status("command -v nano")[0] != 0

vm.run(f"echo {url}/signed > /etc/apk/repositories")
assert "nano-" in vm.run("apk search -U nano", 60)
vm.run("apk add nano", 60)
vm.run("nano --version")

# The local server has no GParted. Nothing is left half installed or running.
status, out = vm.run_status("gparted-up", 60)
assert status != 0 and "cannot install the packages" in out, out
assert vm.run_status("command -v udevd || command -v X")[0] != 0

# Nor gpm, which is not on the ISO.
status, out = vm.run_status("gpm-up", 60)
assert status != 0 and "cannot install the packages" in out, out

# With another build of gpm, and an empty package with its name, gpm-up only
# starts it, also when it is already running. gpm forks before it opens the
# mouse, so its exit status says little. pidof would also find a dead process
# that init has not reaped.
vm.run(f"wget -q -O /usr/bin/gpm {url}/gpm && chmod +x /usr/bin/gpm")
vm.run("apk add --force-non-repository --virtual gpm")
pids = []
for _ in range(2):
    vm.run("gpm-up")
    vm.run("sleep 1; ls -l /proc/$(cat /run/gpm.pid)/fd | grep -q /dev/input/mice")
    vm.run("test -S /dev/gpmctl")
    pids.append(vm.run("cat /run/gpm.pid"))
assert pids[0] != pids[1], pids
vm.stop()
