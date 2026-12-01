#!/usr/bin/env python3
"""Update chipotlai-max's Git source and Bun dependency output hash."""

import datetime
import re
import subprocess
from pathlib import Path

repo = "https://github.com/cyberpapiii/chipotlai-max.git"
package_file = Path("by-name/ch/chipotlai-max/package.nix")
source = package_file.read_text()
revision = subprocess.check_output(["git", "ls-remote", repo, "HEAD"], text=True).split()[0]
current_revision = re.search(r'rev = "([^"]+)";', source).group(1)
version_match = re.search(r'version = "([^"]+)";', source)
if revision == current_revision:
    subprocess.run(["nix-update", "--version", "skip", "--no-src", "--subpackage", "node_modules", "chipotlai-max"], check=True)
    if version_match and version_match.group(1).startswith("unstable-"):
        source = source.replace(
            f'version = "{version_match.group(1)}";',
            f'version = "0-{version_match.group(1)}";',
            1,
        )
        package_file.write_text(source)
    print(f"chipotlai-max is already at upstream revision {revision}; refreshed dependency hash")
    raise SystemExit(0)

url = f"https://github.com/cyberpapiii/chipotlai-max/archive/{revision}.tar.gz"
raw_hash = subprocess.check_output(["nix-prefetch-url", "--unpack", url], text=True).strip()
source_hash = subprocess.check_output(
    ["nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", raw_hash],
    text=True,
).strip()
source, rev_count = re.subn(r'(rev = ")[^"]+(";)', rf"\g<1>{revision}\2", source, count=1)
source, hash_count = re.subn(r'(hash = ")[^"]+(";)', rf"\g<1>{source_hash}\2", source, count=1)
source, version_count = re.subn(
    r'version = "[^"]+";',
    f'version = "0-unstable-{datetime.date.today().isoformat()}";',
    source,
    count=1,
)
if (rev_count, hash_count, version_count) != (1, 1, 1):
    raise SystemExit("Could not update exactly one version, revision, and source hash")
package_file.write_text(source)
subprocess.run(["nix-update", "--version", "skip", "--no-src", "--subpackage", "node_modules", "chipotlai-max"], check=True)
print(f"Updated chipotlai-max to {revision}")
