import json
import re
import subprocess
import tempfile
from datetime import datetime, timezone
from pathlib import Path


PACKAGE = Path("by-name/fl/flightmare/package.nix")
REPOSITORY = "AvidEslami/flightmare"


def run(args):
    return subprocess.run(args, check=True, text=True, capture_output=True).stdout.strip()


def main():
    with tempfile.TemporaryDirectory(prefix="flightmare-update-") as temporary:
        checkout = Path(temporary) / "source"
        run(["git", "clone", "--quiet", "--depth", "1", f"https://github.com/{REPOSITORY}.git", str(checkout)])
        revision = run(["git", "-C", str(checkout), "rev-parse", "HEAD"])
        timestamp = run(["git", "-C", str(checkout), "show", "-s", "--format=%cI", "HEAD"])
    date = datetime.fromisoformat(timestamp.replace("Z", "+00:00")).astimezone(timezone.utc)
    version = f"0-unstable-{date:%Y-%m-%d}"

    archive = f"https://github.com/{REPOSITORY}/archive/{revision}.tar.gz"
    fetched = json.loads(run(["nix", "store", "prefetch-file", "--unpack", "--json", archive]))
    source_hash = fetched["hash"]

    original = PACKAGE.read_text()
    updated = re.sub(
        r'(pname = "flightmare";\s*version = ")[^"]+(")',
        rf'\g<1>{version}\2',
        original,
        count=1,
    )
    updated, rev_count = re.subn(
        r'(owner = "AvidEslami";\s*repo = "flightmare";\s*rev = ")[^"]+(";)',
        rf'\g<1>{revision}\2',
        updated,
        count=1,
    )
    updated, hash_count = re.subn(
        r'(owner = "AvidEslami";\s*repo = "flightmare";\s*rev = "[^"]+";\s*hash = ")[^"]+(";)',
        rf'\g<1>{source_hash}\2',
        updated,
        count=1,
    )
    if rev_count != 1 or hash_count != 1:
        raise SystemExit("could not find the Flightmare source pin; package file was left unchanged")

    PACKAGE.write_text(updated)
    run(["nixfmt", str(PACKAGE)])
    print(f"Updated Flightmare to {version} ({revision})")


if __name__ == "__main__":
    main()
