"""Boot a recovery image in QEMU and drive its shell over the serial port."""

import os
import re
import shutil
import signal
import socket
import subprocess
import tempfile
import time
from pathlib import PurePosixPath

import pexpect

# The prompt has colors.
PROMPT = r"recovery(?:\x1b\[[0-9;]*m)*:[^\r\n]*# "


class VM:
    """After boot, self.disks has the device names of the extra disks, in order.

    The kernel may find the disks in any order, so /dev/vdb and so on are not
    fixed. The serial numbers tell them apart.

    The firmware starts image. esp_files has more files for the ESP, as a
    mapping from their paths there to local paths.
    """

    def __init__(self, image, disks=(), netdev=True, secure_vars=None, esp_files=None):
        self.dir = tempfile.mkdtemp()
        self.output = ""
        self.child = None
        self.disks = []
        self.disk_count = len(disks)
        esp = f"{self.dir}/esp.img"
        files = {"EFI/BOOT/BOOTX64.EFI": image, **(esp_files or {})}
        size = sum(os.path.getsize(path) for path in files.values()) // 2**20 + 16
        with open(esp, "wb") as f:
            f.truncate(max(size, 64) * 2**20)
        subprocess.run(
            ["mkfs.vfat", "-F", "32", esp], check=True, stdout=subprocess.DEVNULL
        )
        # Parents sort before their children.
        for parent in sorted(
            {str(p) for name in files for p in PurePosixPath(name).parents} - {"."}
        ):
            subprocess.run(["mmd", "-i", esp, f"::{parent}"], check=True)
        for name, path in files.items():
            subprocess.run(["mcopy", "-i", esp, path, f"::{name}"], check=True)

        nvram = f"{self.dir}/vars.fd"
        shutil.copyfile(secure_vars or os.environ["OVMF_VARS"], nvram)
        os.chmod(nvram, 0o600)
        self.command = [
            "qemu-system-x86_64",
            "-nodefaults",
            "-no-reboot",
            "-machine",
            "q35,accel=kvm,smm=on",
            "-cpu",
            "host",
            "-smp",
            "2",
            "-m",
            "2048",
            "-global",
            "driver=cfi.pflash01,property=secure,value=on",
            "-drive",
            f"if=pflash,format=raw,unit=0,readonly=on,file={os.environ['OVMF_CODE']}",
            "-drive",
            f"if=pflash,format=raw,unit=1,file={nvram}",
            "-device",
            "qemu-xhci,id=usb",
            "-vga",
            "std",
            "-display",
            "none",
            "-serial",
            "stdio",
            "-monitor",
            f"unix:{self.dir}/monitor,server,nowait",
        ]
        for i, disk in enumerate([esp, *disks]):
            boot = ",bootindex=0" if i == 0 else ""
            self.command += [
                "-drive",
                f"if=none,format=raw,id=disk{i},file={disk}",
                "-device",
                f"virtio-blk-pci,drive=disk{i},serial=disk{i}{boot}",
            ]
        if netdev:
            # "isolated" has a link, but nothing else is on the network.
            backend = "hubport,hubid=1" if netdev == "isolated" else "user"
            self.command += [
                "-netdev",
                f"{backend},id=net0",
                "-device",
                "e1000e,netdev=net0,id=nic0",
            ]

    def boot(self, warnings=()):
        """Wait for the shell. init must give exactly these warnings."""
        self.child = pexpect.spawn(
            self.command[0],
            self.command[1:],
            encoding="utf-8",
            codec_errors="replace",
            echo=False,
        )
        try:
            self.child.expect(PROMPT, timeout=60)
        finally:
            before = self.child.before
            self.output += before if isinstance(before, str) else ""
            # Drop escape codes and the firmware's screenfuls of blank lines.
            text = re.sub(r"\x1b\[[0-9;?=]*[A-Za-z]|\r", "", self.output)
            print(re.sub(r"\n\s*\n+", "\n", text), flush=True)
        found = re.findall(r"init: warning: ([^\r\n]*)", self.output)
        assert found == list(warnings), f"init warned: {found}"
        # Read commands with a plain loop, so line editing and echo stay out of
        # the way of the output.
        self.child.sendline(
            "dmesg -n 1; stty -echo; echo READY$((1+1)); "
            'while IFS= read -r line; do eval "$line"; done'
        )
        self.child.expect(r"READY2\r*\n", timeout=10)
        for i in range(1, self.disk_count + 1):
            path = self.run(f"grep -lx disk{i} /sys/block/vd*/serial").strip()
            self.disks.append(f"/dev/{path.split('/')[3]}")

    def run_status(self, cmd, timeout=30):
        """Run cmd in a subshell. Return (status, output)."""
        print(f"$ {cmd}", flush=True)
        self.child.sendline(f"( {cmd} ) 2>&1; echo @END:$?@")
        self.child.expect(r"@END:(\d+)@\r*\n", timeout=timeout)
        out = self.child.before.replace("\r", "")
        status = int(self.child.match.group(1))
        print(f"{out}[{status}]", flush=True)
        return status, out

    def run(self, cmd, timeout=30):
        status, out = self.run_status(cmd, timeout)
        if status != 0:
            raise AssertionError(f"{cmd!r} exited with {status}:\n{out}")
        return out

    def monitor(self, cmd):
        """Send one command to the QEMU monitor and return its reply."""
        with socket.socket(socket.AF_UNIX) as s:
            s.connect(f"{self.dir}/monitor")
            s.settimeout(1)
            s.sendall(cmd.encode() + b"\n")
            reply = b""
            deadline = time.time() + 1
            while time.time() < deadline:
                try:
                    reply += s.recv(4096)
                except TimeoutError:
                    break
        return re.sub(r"\x1b\[[^A-Za-z]*[A-Za-z]", "", reply.decode(errors="replace"))

    def stop(self):
        if self.child:
            # close() fails if QEMU is not gone 0.1 s after each signal, which can
            # be too short while other checks run.
            self.child.kill(signal.SIGTERM)
            deadline = time.time() + 30
            while self.child.isalive() and time.time() < deadline:
                time.sleep(0.1)
            self.child.close(force=True)
        shutil.rmtree(self.dir, ignore_errors=True)


def blank_disk(size_mb):
    with tempfile.NamedTemporaryFile(suffix=".img", delete=False) as f:
        f.truncate(size_mb * 2**20)
    return f.name
