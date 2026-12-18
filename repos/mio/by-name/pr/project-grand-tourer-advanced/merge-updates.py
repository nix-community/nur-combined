#!/usr/bin/env python3
"""Run the original GT6 installer in RPCS3 and wait for its update markers."""
import subprocess
import sys
import time
from contextlib import suppress
from pathlib import Path


def progress(usrdir):
    pending = list(usrdir.glob("TPPS-*"))
    last_write = 0
    for path in (usrdir / "PDIPFS").rglob("*"):
        with suppress(FileNotFoundError):
            last_write = max(last_write, path.stat().st_mtime_ns)
    return (
        len(pending),
        sum(path.is_file() for folder in pending for path in folder.rglob("*")),
        (usrdir / "UPDATING").exists(),
        (usrdir / "update.txt").exists(),
        last_write,
    )


def main():
    disc, usrdir, log = map(Path, sys.argv[1:])
    last = progress(usrdir)
    if not last[0] or not last[3]:
        raise SystemExit("Expected the staged GT6 update chain and update.txt")

    with log.open("wb") as output, subprocess.Popen(
        ["rpcs3", "--no-gui", disc / "PS3_GAME/USRDIR/EBOOT.BIN"],
        stdout=output,
        stderr=subprocess.STDOUT,
    ) as game:
        try:
            last_change = time.monotonic()
            print(f"GT6 update installation started with {last[1]} files", flush=True)
            while True:
                current = progress(usrdir)
                if current[:4] == (0, 0, False, False):
                    print("GT6 update installation completed", flush=True)
                    return
                if game.poll() is not None:
                    raise RuntimeError(f"RPCS3 exited with status {game.returncode}")
                now = time.monotonic()
                if current != last:
                    if current[0] != last[0]:
                        print(f"GT6 update folders remaining: {current[0]}", flush=True)
                    last, last_change = current, now
                if now - last_change >= 900:
                    raise RuntimeError("GT6 update installation made no progress for 15 minutes")
                time.sleep(5)
        except RuntimeError as err:
            with log.open("rb") as details:
                details.seek(max(0, log.stat().st_size - 16384))
                sys.stderr.buffer.write(details.read())
            raise SystemExit(str(err)) from err
        finally:
            if game.poll() is None:
                game.terminate()
                try:
                    game.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    game.kill()


if __name__ == "__main__":
    main()
