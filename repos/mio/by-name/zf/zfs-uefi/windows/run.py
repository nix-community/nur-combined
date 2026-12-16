#!/usr/bin/env python3
"""Driver for the Windows-on-ZFS boot test, development copy.

Phases:
  media      build the three disk images (Windows disk, pool disk, tools USB)
  install    unattended Windows install (Windows disk + ISO + tools USB only)
  provision  boot the installed Windows with the pool disk attached; the
             RunOnce stage2 script creates the encrypted pool, copies the tree
             and exports the pool
  boot       boot the pool disk alone through quibble + zfs.efi
  all        install, provision, boot
"""
import json
import os
import shutil
import socket
import subprocess
import sys
import time

WORK = os.environ["WORK"]
OVMF = os.environ["OVMF"]
ISO = os.environ["WINDOWS_ISO"]
ZFS_EFI = os.environ["ZFS_EFI"]
QUIBBLE = os.environ["QUIBBLE"]
FONT = os.environ.get("QUIBBLE_FONT")
TOOLS = os.environ.get("TOOLS", "/tmp/winzfs")
VC_REDIST = os.environ.get("VC_REDIST", os.path.join(TOOLS, "vc_redist.x64.exe"))
OPENZFS_EXE = os.environ.get("OPENZFS_EXE", os.path.join(TOOLS, "OpenZFSOnWindows.exe"))
HERE = os.path.dirname(os.path.abspath(__file__))

PASSPHRASE = "correct horse battery staple"
WIN_DISK = os.path.join(WORK, "win.img")
POOL_DISK = os.path.join(WORK, "pool.img")
USB_DISK = os.path.join(WORK, "tools.img")
ESP_OFFSET = 1048576      # 1 MiB, as on the hand-built pool disks
ESP_SIZE = 64 * 1024 * 1024
FLOPPY = os.path.join(WORK, "answer.img")


def log(msg):
    print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)


def run(*args, **kw):
    log("run: " + " ".join(args))
    subprocess.run(args, check=True, **kw)


def build_media():
    log("building media")

    # The Windows disk gets its GPT from Setup, so the file only has to exist.
    if not os.path.exists(WIN_DISK):
        run("truncate", "-s", "64G", WIN_DISK)

    # Pool disk: ESP at 1 MiB (partition 1) then the pool (partition 2), which
    # is what freeldr.ini's partition(2) and zfs_boot_import point at.  The
    # ESP stays empty until the boot phase, so Windows never boots through
    # quibble instead of its own boot manager while it is being provisioned.
    if not os.path.exists(POOL_DISK):
        run("truncate", "-s", "64G", POOL_DISK)
        run(
            "sgdisk", "--clear",
            "--new=1:2048:133119", "--typecode=1:ef00",
            "--new=2:133120:0", "--typecode=2:6a898cc3-1dd2-11b2-99a6-080020736631",
            POOL_DISK,
        )

    # Tools "USB stick": the answer file plus the installers and the
    # provisioning script.  A 1.44 MB floppy carries the answer file itself:
    # Windows Setup always scans the floppy drive (the USB stick is not picked
    # up reliably), and the stick then only has to be found by the script.
    # Windows does not assign a drive letter to a partitionless FAT volume on
    # a USB mass storage device, so the tools disk must carry a partition
    # table.  One GPT partition covering the whole disk is what Windows mounts.
    if not os.path.exists(USB_DISK):
        run("truncate", "-s", "512M", USB_DISK)
        run("sgdisk", "--clear", "--new=1:2048:0", "--typecode=1:0700", USB_DISK)
        usb_esp = os.path.join(WORK, "usb.img")
        if os.path.exists(usb_esp):
            os.unlink(usb_esp)
        # 510 MiB partition at 1 MiB.
        run("truncate", "-s", "534773760", usb_esp)
        run("mkfs.vfat", "-F", "32", "-n", "ZFS-TOOLS", usb_esp)
        tools_tree = os.path.join(WORK, "usb")
        shutil.rmtree(tools_tree, ignore_errors=True)
        os.makedirs(os.path.join(tools_tree, "zfs"))
        shutil.copyfile(os.path.join(HERE, "autounattend.xml"),
                        os.path.join(tools_tree, "autounattend.xml"))
        shutil.copyfile(os.path.join(HERE, "provision.ps1"),
                        os.path.join(tools_tree, "zfs/provision.ps1"))
        shutil.copyfile(VC_REDIST,
                        os.path.join(tools_tree, "zfs/vc_redist.x64.exe"))
        shutil.copyfile(OPENZFS_EXE,
                        os.path.join(tools_tree, "zfs/OpenZFSOnWindows.exe"))
        run("mcopy", "-s", "-i", usb_esp,
            os.path.join(tools_tree, "zfs"), "::/")
        with open(usb_esp, "rb") as src, open(USB_DISK, "r+b") as dst:
            dst.seek(1048576)
            shutil.copyfileobj(src, dst)

    if not os.path.exists(FLOPPY):
        run("truncate", "-s", "1474560", FLOPPY)
        run("mkfs.vfat", "-F", "12", "-n", "ANSWER", FLOPPY)
        run("mcopy", "-i", FLOPPY, os.path.join(HERE, "autounattend.xml"), "::/")
    log("media ready")


def write_pool_esp():
    """Put quibble, zfs.efi and freeldr.ini on the pool disk's ESP."""
    esp_tree = os.path.join(WORK, "esp")
    shutil.rmtree(esp_tree, ignore_errors=True)
    os.makedirs(os.path.join(esp_tree, "EFI/BOOT/drivers"))
    os.makedirs(os.path.join(esp_tree, "drivers"))
    shutil.copyfile(os.path.join(QUIBBLE, "share/quibble/quibble.efi"),
                    os.path.join(esp_tree, "EFI/BOOT/BOOTX64.EFI"))
    if FONT:
        shutil.copyfile(FONT, os.path.join(esp_tree, "EFI/BOOT/font.ttf"))
    for rel in ("EFI/BOOT/drivers/zfs.efi", "drivers/zfs.efi"):
        shutil.copyfile(ZFS_EFI, os.path.join(esp_tree, rel))
    with open(os.path.join(esp_tree, "EFI/BOOT/freeldr.ini"), "w") as f:
        f.write(
            "[FREELOADER]\nTimeOut=1\nDefaultOS=Windows\n\n"
            "[Operating Systems]\nWindows=\"Windows 11 on ZFS\"\n\n"
            "[Windows]\n"
            "SystemPath=multi(0)disk(0)rdisk(0)partition(2)\\Windows\n"
        )

    # The ESP is a separate small image that is then written into the disk
    # at 1 MiB: mkfs.fat cannot format just a slice of an existing file,
    # and formatting the whole file would wipe the pool partition.
    esp_img = os.path.join(WORK, "esp.img")
    if os.path.exists(esp_img):
        os.unlink(esp_img)
    run("truncate", "-s", str(ESP_SIZE), esp_img)
    run("mkfs.vfat", "-F", "32", "-n", "ESP", esp_img)
    run("mcopy", "-s", "-i", esp_img,
        os.path.join(esp_tree, "EFI"), os.path.join(esp_tree, "drivers"), "::/")
    with open(esp_img, "rb") as src, open(POOL_DISK, "r+b") as dst:
        dst.seek(ESP_OFFSET)
        shutil.copyfileobj(src, dst)


def qmp_connect(path):
    deadline = time.time() + 120
    while not os.path.exists(path):
        if time.time() > deadline:
            raise RuntimeError("QMP socket did not appear")
        time.sleep(0.1)
    s = socket.socket(socket.AF_UNIX)
    s.settimeout(120)
    s.connect(path)
    f = s.makefile("rwb")

    def read():
        while True:
            line = f.readline()
            if not line:
                raise RuntimeError("qmp closed")
            msg = json.loads(line)
            if "event" not in msg:
                return msg

    def cmd(name, **args):
        f.write((json.dumps({"execute": name, "arguments": args}) + "\n").encode())
        f.flush()
        return read()

    read()
    cmd("qmp_capabilities")
    return cmd


QEMU_COMMON = [
    "qemu-system-x86_64", "-machine", "q35", "-m", "8192", "-smp", "4",
    "-accel", "kvm", "-cpu", "host", "-display", "none", "-no-shutdown",
]


def pflash_args(vars_fd):
    return [
        "-drive", "if=pflash,format=raw,unit=0,readonly=on,file="
                  + os.path.join(OVMF, "FV/OVMF_CODE.fd"),
        "-drive", "if=pflash,format=raw,unit=1,file=" + vars_fd,
    ]


def serial_tail(path):
    try:
        return open(path, "rb").read().decode("latin-1")
    except FileNotFoundError:
        return ""


def wait_serial(path, needle, timeout, qemu=None):
    end = time.time() + timeout
    while time.time() < end:
        if needle in serial_tail(path):
            return True
        if qemu is not None and qemu.poll() is not None:
            return False
        time.sleep(1)
    return False


def start_qemu(tag, extra, serial):
    qmp_path = os.path.join(WORK, f"qmp-{tag}.sock")
    vars_fd = os.path.join(WORK, f"VARS-{tag}.fd")
    for p in (serial, qmp_path):
        if os.path.exists(p):
            os.unlink(p)
    shutil.copyfile(os.path.join(OVMF, "FV/OVMF_VARS.fd"), vars_fd)
    os.chmod(vars_fd, 0o644)
    cmdline = QEMU_COMMON + [
        "-serial", "file:" + serial,
        "-qmp", "unix:" + qmp_path + ",server,nowait",
    ] + pflash_args(vars_fd) + extra
    log("qemu: " + " ".join(cmdline))
    qemu_log = open(os.path.join(WORK, f"qemu-{tag}.log"), "wb")
    qemu = subprocess.Popen(cmdline, stdout=qemu_log, stderr=subprocess.STDOUT)
    try:
        cmd = qmp_connect(qmp_path)
    except Exception:
        qemu_log.flush()
        raise RuntimeError(
            f"QEMU for {tag} did not start:\n"
            + open(os.path.join(WORK, f"qemu-{tag}.log")).read()[-4000:])
    return qemu, cmd


def stop_qemu(qemu, cmd):
    try:
        for _ in range(120):
            if cmd("query-status")["return"]["status"] == "shutdown":
                break
            time.sleep(2)
        cmd("quit")
    except Exception:
        pass
    if qemu.poll() is None:
        qemu.terminate()
        try:
            qemu.wait(120)
        except subprocess.TimeoutExpired:
            qemu.kill()
    log("qemu stopped")


def boot_from_cd(cmd, serial):
    """Answer the "Press any key to boot from CD" prompt.

    The keys have to keep coming while the prompt is on screen, which starts a
    few seconds after OVMF dispatches the CD entry, so they are sent on a timer
    rather than once the dispatch line appears.
    """
    start = time.time()
    while time.time() - start < 25:
        # A letter key satisfies the "press any key" check and does not press
        # a button in Setup's own windows, unlike Space, which hits Cancel.
        # Shift does not count for that check at all.
        cmd("send-key", keys=[{"type": "qcode", "data": "a"}])
        time.sleep(0.5)


def wait_provision(serial, qemu, cmd, done, timeout=5400, progress_name="phase",
                   min_elapsed=0):
    start = time.time()
    last = 0
    while time.time() - start < timeout:
        tail = serial_tail(serial)
        if done in tail:
            return "done"
        if "[zfs-provision] stage1 FAILED" in tail or "[zfs-provision] FAILED:" in tail:
            return "failed"
        if time.time() - last > 60:
            last = time.time()
            try:
                cmd("human-monitor-command",
                    **{"command-line": "screendump " + os.path.join(WORK, progress_name + ".ppm")})
                status = cmd("query-status")["return"]["status"]
            except Exception:
                status = "?"
            log(f"{progress_name}: {int(time.time() - start)}s, status {status}, "
                f"serial {len(tail)} B")
            if status == "shutdown" and time.time() - start >= min_elapsed:
                return "shutdown"
        time.sleep(5)
    return "timeout"


def phase_install():
    serial = os.path.join(WORK, "serial-install.log")
    qemu, cmd = start_qemu("install", [
        "-drive", "file=" + WIN_DISK + ",format=raw,if=ide,index=0",
        "-drive", "file=" + ISO + ",media=cdrom,if=ide,index=2",
        "-drive", "file=" + FLOPPY + ",format=raw,if=floppy",
        "-device", "qemu-xhci",
        "-drive", "id=usb0,file=" + USB_DISK + ",format=raw,if=none",
        "-device", "usb-storage,drive=usb0",
    ], serial)
    try:
        boot_from_cd(cmd, serial)
        result = wait_provision(serial, qemu, cmd, "stage1 done",
                                timeout=3600, progress_name="install",
                                min_elapsed=120)
    finally:
        stop_qemu(qemu, cmd)
    print(serial_tail(serial)[-8000:])
    return result in ("done", "shutdown")


def phase_provision():
    serial = os.path.join(WORK, "serial-provision.log")
    qemu, cmd = start_qemu("provision", [
        "-drive", "file=" + WIN_DISK + ",format=raw,if=ide,index=0",
        "-drive", "file=" + POOL_DISK + ",format=raw,if=ide,index=1",
    ], serial)
    try:
        result = wait_provision(serial, qemu, cmd, "PROVISION done",
                                timeout=5400, progress_name="provision",
                                min_elapsed=300)
    finally:
        stop_qemu(qemu, cmd)
    print(serial_tail(serial)[-12000:])
    return result in ("done", "shutdown")


def phase_boot():
    write_pool_esp()
    serial = os.path.join(WORK, "serial-boot.log")
    qemu, cmd = start_qemu("boot", [
        "-drive", "file=" + POOL_DISK + ",format=raw,if=ide,index=1",
    ], serial)
    ok = False
    try:
        if not wait_serial(serial, "dataset is encrypted", 300, qemu):
            log("no passphrase prompt")
        else:
            time.sleep(1)
            for ch in PASSPHRASE:
                cmd("send-key", keys=[{"type": "qcode",
                                       "data": "spc" if ch == " " else ch}])
            cmd("send-key", keys=[{"type": "qcode", "data": "ret"}])
            if wait_serial(serial, "dataset key loaded", 300, qemu):
                log("dataset key loaded")
            if wait_serial(serial, "ZFS: read /Windows/system32/ntoskrnl.exe", 300, qemu):
                log("ntoskrnl.exe read from the encrypted dataset")
                ok = True
        for i in range(6):
            cmd("human-monitor-command",
                **{"command-line": "screendump " + os.path.join(WORK, f"boot-{i}.ppm")})
            time.sleep(5)
    finally:
        stop_qemu(qemu, cmd)
    print(serial_tail(serial)[-8000:])
    return ok


if __name__ == "__main__":
    phase = sys.argv[1]
    os.makedirs(WORK, exist_ok=True)
    build_media()
    if phase == "media":
        sys.exit(0)
    if phase == "install":
        sys.exit(0 if phase_install() else 1)
    if phase == "provision":
        sys.exit(0 if phase_provision() else 1)
    if phase == "boot":
        sys.exit(0 if phase_boot() else 1)
    if phase == "all":
        sys.exit(0 if (phase_install() and phase_provision() and phase_boot()) else 1)
    raise SystemExit("unknown phase " + phase)
