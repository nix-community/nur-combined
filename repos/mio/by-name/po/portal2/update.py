"""Update the Portal 2 archive and its compatible reconstruction together."""

import argparse
from datetime import date
import json
from pathlib import Path
import re
import subprocess
from tempfile import NamedTemporaryFile


def update_pin(expression, binding, revision, lfs=False):
    pattern = rf'({binding} = fetchgit \{{\n)(.*?)(\n +\}};)'
    block = re.search(pattern, expression, re.DOTALL)
    if block is None:
        raise SystemExit(f"Missing fetchgit block for {binding}")

    pin = block[2]
    fields = dict(re.findall(r'(url|rev|hash) = "([^"]+)";', pin))
    if revision == fields["rev"]:
        return expression, None

    command = [
        "nix-prefetch-git", "--quiet", "--fetch-submodules",
        "--url", fields["url"], "--rev", revision,
    ]
    if lfs:
        command.append("--fetch-lfs")
    metadata = json.loads(subprocess.check_output(command, text=True))
    if metadata["rev"] != revision or not metadata["hash"].startswith("sha256-"):
        raise SystemExit(f"Unexpected fetch metadata for {binding}")

    for field in ("rev", "hash"):
        pin = pin.replace(f'{field} = "{fields[field]}";', f'{field} = "{metadata[field]}";')
    return expression[: block.start(2)] + pin + expression[block.end(2) :], metadata


parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("source_rev", help="full commit ID for the archive")
parser.add_argument("reconstruction_rev", help="full commit ID for the matching overlay")
args = parser.parse_args()
for revision in (args.source_rev, args.reconstruction_rev):
    if not re.fullmatch(r"[0-9a-f]{40}", revision):
        parser.error("both revisions must be full lowercase Git commit IDs")

root = subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip()
package = Path(root) / "by-name/po/portal2/package.nix"
original = package.read_text()
updated, source = update_pin(original, "src", args.source_rev, lfs=True)
updated, _ = update_pin(updated, "reconstruction", args.reconstruction_rev)
if source is not None:
    source_date = date.fromisoformat(source["date"][:10])
    updated, count = re.subn(
        r'(?m)^  version = "0-unstable-\d{4}-\d{2}-\d{2}";$',
        f'  version = "0-unstable-{source_date}";',
        updated,
    )
    if count != 1:
        raise SystemExit("Expected one Portal 2 unstable version")

if updated != original:
    with NamedTemporaryFile(mode="w", dir=package.parent, delete=False) as output:
        temporary = Path(output.name)
        output.write(updated)
    try:
        temporary.chmod(package.stat().st_mode)
        temporary.replace(package)
    finally:
        temporary.unlink(missing_ok=True)
