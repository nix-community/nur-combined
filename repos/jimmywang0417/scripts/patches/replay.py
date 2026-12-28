"""Replay the real Tray breakage without checking out historical CI code."""

import argparse
from pathlib import Path
from tempfile import TemporaryDirectory

from .engine import apply
from .inputs import TRAY, patch_path, run, source
from .runner import migrate, snapshot
from .syntax import Refuse, require


def replay(build=True):
    with TemporaryDirectory() as tmp:
        old, new = Path(tmp)/"old", Path(tmp)/"new"
        for dest, commit in ((old, "e9e5a8d387729e84b7afdfd69365cba6cb11fab3"),
                             (new, "54be7e1fbc62b3878a804e11c83a92dfa63c8c54")):
            snapshot(dest)
            for name in ("default.nix", "Cargo.lock", patch_path(TRAY).name):
                path = Path("pkgs", TRAY, name)
                (dest/path).write_text(run("git", "show", f"{commit}:{path}"))
        fresh = source(TRAY, new)
        try:
            apply(fresh, (old/patch_path(TRAY)).read_text())
        except Refuse as err:
            print("Reproduced patch failure", err)
        else:
            raise AssertionError("historical patch unexpectedly applied")
        label, diff = migrate(TRAY, old, new, build=build, history=())
        require(label == "intent", "did not exercise semantic repair")
        repaired = apply(fresh, diff)
        reference = apply(fresh, (new/patch_path(TRAY)).read_text())
        require(repaired["src/config.rs"] == reference["src/config.rs"], "different production fix")
        require("default must not start" in repaired["src/state.rs"], "missing behavior test")
        print("Historical repair matches the reviewed production fix")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--dry-run", action="store_true")
    replay(not parser.parse_args().dry_run)
