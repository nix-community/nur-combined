#!/usr/bin/python3
"""Keep the vendor daemon and self-updater in one systemd-owned process group.

The updater kills/replaces the daemon and forks its own successor. A stable
parent prevents systemd from tearing down that handoff. No update protocol or
binary patch is implemented here; downloads and installation remain native.
"""

import ctypes
import os
import signal
import subprocess
import time
from pathlib import Path

WORK = Path("/usr/sbin/leigod")
NETWORK = Path(__file__).with_name("leigod-network")
FLAG = Path("/tmp/acc/upgrade_flag")
COMMANDS = {
    "daemon": [
        str(WORK / "acc-gw.router.arm64"),
        "-r",
        "daemon",
        "-m",
        "tproxy",
        "-p",
        "5588",
        "-l",
        "0.0.0.0",
    ],
    "upgrade": [str(WORK / "acc_upgrade_monitor"), "-r", "upgrade"],
}
GRACE = 15  # Vendor successors sleep 10 seconds before taking the upgrade lock.
MAX_HANDOFF = 600


def roles_in_group(group, members):
    roles = {}
    # cgroup v2 can list a PID twice during migration. Recheck membership
    # because the process may have exited or moved since the snapshot.
    for pid in set(members.read_text().split()):
        proc = Path("/proc", pid)
        try:
            if (proc / "cgroup").read_bytes() != group:
                continue
            args = (proc / "cmdline").read_bytes().rstrip(b"\0").split(b"\0")
            executable = os.readlink(proc / "exe").removesuffix(" (deleted)")
            if not executable.startswith(
                (str(WORK) + "/", "/tmp/acc/", "/var/lib/leigod/runtime/")
            ):
                continue
            if b"-r" in args:
                role = args[args.index(b"-r") + 1].decode()
                if role in (*COMMANDS, "web", "acc"):
                    roles.setdefault(role, []).append(
                        (int(pid), [a.decode() for a in args])
                    )
        except (FileNotFoundError, ProcessLookupError, PermissionError, IndexError):
            continue
    return roles


def stop_engine(roles):
    for role in ("daemon", "web", "acc"):
        for pid, _ in roles.get(role, []):
            try:
                os.kill(pid, signal.SIGKILL)
            except ProcessLookupError:
                pass


def main():
    # Adopt/reap the double-forked successors instead of leaking zombies to PID 1.
    libc = ctypes.CDLL(None, use_errno=True)
    if libc.prctl(36, 1, 0, 0, 0) != 0:  # PR_SET_CHILD_SUBREAPER
        raise OSError(ctypes.get_errno(), "PR_SET_CHILD_SUBREAPER")
    group = Path("/proc/self/cgroup").read_bytes()
    relative_group = group.decode().strip().split("::/", 1)[1]
    members = Path("/sys/fs/cgroup", relative_group, "cgroup.procs")
    # A service restart kills its whole cgroup. A persistent marker with no
    # surviving roles is an interrupted install, not a live handoff to wait for.
    if FLAG.exists() and not roles_in_group(group, members):
        FLAG.replace(FLAG.with_name("upgrade_flag.interrupted"))
        print(
            "Interrupted upgrade marker archived; starting installed binaries",
            flush=True,
        )
    stopping = False

    def stop(signum, frame):
        nonlocal stopping
        stopping = True  # systemd KillMode=control-group handles all descendants.

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    missing = {role: time.monotonic() - GRACE for role in COMMANDS}
    upgrading_since = None
    dns_fallback = None
    while not stopping:
        try:
            while os.waitpid(-1, os.WNOHANG)[0]:
                pass
        except ChildProcessError:
            pass
        now = time.monotonic()
        roles = roles_in_group(group, members)
        idle = not roles.get("acc")
        if idle != dns_fallback:
            subprocess.run([NETWORK, "dns-on" if idle else "dns-off"], check=True)
            dns_fallback = idle
            print(
                f"Idle DNS forwarding {'enabled' if idle else 'disabled'}", flush=True
            )
        if FLAG.exists():
            if upgrading_since is None:
                upgrading_since = now
                print("Native upgrade handoff started", flush=True)
            if now - upgrading_since < MAX_HANDOFF:
                missing = {role: now for role in COMMANDS}
                time.sleep(1)
                continue
            # Let systemd stop the ENTIRE group before recovery; never spawn a
            # competing daemon alongside a stuck installer still replacing files.
            raise TimeoutError(
                "Native upgrade exceeded 600 seconds; restart whole group"
            )
        elif upgrading_since is not None:
            print("Native upgrade handoff ended", flush=True)
            upgrading_since = None
            missing = {role: now for role in COMMANDS}
        # The original updater hardcodes -l 10.20.30.40 when it forks a daemon.
        # Restore this appliance's launch parameters after the native install.
        if any(
            args[1:] != COMMANDS["daemon"][1:] for _, args in roles.get("daemon", [])
        ):
            print(
                "Replacing native daemon with configured launch parameters", flush=True
            )
            stop_engine(roles)
            missing["daemon"] = now
            roles.pop("daemon", None)
        for role, command in COMMANDS.items():
            if role in roles:
                missing[role] = now
            elif now - missing[role] >= GRACE:
                if role == "daemon":
                    # Reap leftover workers before rebuilding their rules.
                    stop_engine(roles)
                    subprocess.run([NETWORK, "cleanup"], check=True)
                # Recreate only a missing monitor entry; native upgrades own its symlink.
                monitor = WORK / "acc_upgrade_monitor"
                if role == "upgrade" and not monitor.exists():
                    monitor.unlink(missing_ok=True)
                    monitor.symlink_to("acc-gw.router.arm64")
                child = subprocess.Popen(command)
                print(f"Started {role}, pid={child.pid}", flush=True)
                missing[role] = now
        time.sleep(1)


if __name__ == "__main__":
    main()
