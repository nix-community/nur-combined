#!/usr/bin/env python3
"""Update nm2nix from the upstream default branch and refresh its source hash."""

import datetime
import re
import subprocess
from pathlib import Path

repo = "https://github.com/janik-haag/nm2nix.git"
package_file = Path("by-name/nm/nm2nix/package.nix")
revision = subprocess.check_output(
    ["git", "ls-remote", repo, "HEAD"], text=True
).split()[0]
source = package_file.read_text()
current_revision = re.search(r'rev = "([^"]+)";', source).group(1)
if revision == current_revision:
    print(f"nm2nix is already up to date at {revision}")
    raise SystemExit(0)

date = datetime.date.today().isoformat()

raw_hash = subprocess.check_output(
    ["nix-prefetch-url", "--unpack", f"https://github.com/janik-haag/nm2nix/archive/{revision}.tar.gz"],
    text=True,
).strip()
hash_sri = subprocess.check_output(
    ["nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", raw_hash],
    text=True,
).strip()
source, rev_count = re.subn(r'(rev = ")[^"]+(";)', rf"\g<1>{revision}\2", source, count=1)
source, hash_count = re.subn(r'(hash = ")[^"]+(";)', rf"\g<1>{hash_sri}\2", source, count=1)
source, version_count = re.subn(r'version = "0-unstable-[0-9-]+";', f'version = "0-unstable-{date}";', source, count=1)
if (rev_count, hash_count, version_count) != (1, 1, 1):
    raise SystemExit("Could not update exactly one version, revision, and source hash")
package_file.write_text(source)
print(f"Updated nm2nix to {revision} ({date})")
