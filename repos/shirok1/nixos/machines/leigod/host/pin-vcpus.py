#!/usr/bin/python3
"""Pin this appliance's two QEMU vCPU threads to host CPUs 0 and 1."""

import os
import sys
import time
from pathlib import Path


def main():
    tasks = Path(f"/proc/{int(sys.argv[1])}/task")
    cpus = {"CPU 0/KVM": 0, "CPU 1/KVM": 1}
    deadline = time.monotonic() + 10
    while True:
        found = {}
        for task in tasks.iterdir():
            try:
                name = (task / "comm").read_text().strip()
            except FileNotFoundError:
                continue
            if name in cpus:
                found[cpus[name]] = int(task.name)
        if len(found) == len(cpus):
            break
        if time.monotonic() >= deadline:
            raise RuntimeError("QEMU's two KVM vCPU threads did not appear")
        time.sleep(0.1)

    for cpu, tid in sorted(found.items()):
        os.sched_setaffinity(tid, {cpu})
        if os.sched_getaffinity(tid) != {cpu}:
            raise RuntimeError(f"vCPU {cpu} affinity verification failed")
        print(f"vCPU {cpu}: TID {tid} -> host CPU {cpu}")


if __name__ == "__main__":
    main()
