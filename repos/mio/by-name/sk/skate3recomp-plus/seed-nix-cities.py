"""Copy the build's prepared cities into a fresh writable profile."""
import fcntl
from pathlib import Path
import subprocess
import sys
import tempfile


def seed(source: Path, profile: Path) -> None:
    state = profile / "install-state"
    ready = state / "nix-cities-ready"
    pending = state / "nix-cities-pending"
    destinations = ("game", "mods/skate2", "0000000000000000/454108E6")

    with (state / "nix-cities.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if ready.exists():
            return
        if not pending.exists():
            # Leave existing installations and upstream recovery alone.
            if (state / "nsv-transaction.json").exists() or any(
                (profile / name).exists() or (profile / name).is_symlink()
                for name in destinations
            ):
                return
            pending.touch()

        for name in destinations:
            target = profile / name
            if target.exists() or target.is_symlink():
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            with tempfile.TemporaryDirectory(prefix=".nix-cities-", dir=target.parent) as stage:
                staged = Path(stage) / "content"
                subprocess.run(
                    ["@cp@", "-R", "--reflink=auto", "--", source / name, staged],
                    check=True,
                )
                subprocess.run(["@chmod@", "-R", "u+w", staged], check=True)
                staged.rename(target)

        pending.rename(ready)


if __name__ == "__main__":
    seed(Path(sys.argv[1]), Path(sys.argv[2]))
