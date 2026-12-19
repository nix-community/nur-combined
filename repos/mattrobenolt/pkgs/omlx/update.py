#!/usr/bin/env python3
"""Update omlx package."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent.parent / "scripts"))

from updater import (
    fetch_release,
    load_hashes,
    release_asset_hashes,
    save_if_changed,
    should_update,
)

SCRIPT_DIR = Path(__file__).parent
HASHES_FILE = SCRIPT_DIR / "hashes.json"
OWNER = "jundot"
REPO = "omlx"


def main() -> None:
    data = load_hashes(HASHES_FILE)
    current = data["version"]
    latest = fetch_release(OWNER, REPO)["tag_name"].lstrip("v")
    print(f"Current: {current}, Latest: {latest}")

    version = latest if should_update(current, latest) else current
    release = fetch_release(OWNER, REPO, f"v{version}")
    hashes = release_asset_hashes(
        release,
        {
            "aarch64-darwin": f"oMLX-{version}-macos26-27.dmg",
            "aarch64-darwin-sequoia": f"oMLX-{version}-macos15-sequoia.dmg",
        },
    )

    if not save_if_changed(HASHES_FILE, {"hashes": hashes, "version": version}):
        print("Already up to date")
        return

    if version != current:
        print(f"Updated omlx to {version}")
    else:
        print(f"Repaired drifted hashes for omlx {version}")


if __name__ == "__main__":
    main()
