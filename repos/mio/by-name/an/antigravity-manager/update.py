import json
import re
import subprocess
import sys
from pathlib import Path
from tempfile import NamedTemporaryFile

pname, asset_json = sys.argv[1:]
assets = json.loads(asset_json)
package = Path("by-name/an") / pname / "package.nix"
text = package.read_text()
current = re.search(r'^  version = "([0-9]+\.[0-9]+\.[0-9]+)";$', text, re.M)
release = re.search(
    r'^    url = "(https://github\.com/[^/"]+/[^/"]+)/releases/download/'
    r'([a-z-]+)\$\{version\}/[^"]+_\$\{package\.assetSuffix\}";$',
    text,
    re.M,
)
if not current or not release:
    sys.exit(f"Could not read the version and release URL from {package}")

homepage, prefix = release.groups()
template = release[0].split('"')[1]
refs = subprocess.check_output(
    ["git", "ls-remote", "--refs", "--tags", "--sort=-version:refname", homepage, f"{prefix}*"],
    text=True,
)
stable = re.compile(rf"refs/tags/{re.escape(prefix)}([0-9]+\.[0-9]+\.[0-9]+)")
latest = next(
    (match[1] for ref in refs.splitlines() if (match := stable.fullmatch(ref.split()[1]))),
    None,
)
if latest is None:
    sys.exit(f"No stable {pname} tag found")
if tuple(map(int, latest.split("."))) <= tuple(map(int, current[1].split("."))):
    sys.exit(0)

updated = text[:current.start(1)] + latest + text[current.end(1):]
for system, suffix in assets.items():
    url = template.replace("${version}", latest).replace("${package.assetSuffix}", suffix)
    digest = subprocess.check_output(["nix-prefetch-url", "--type", "sha256", url], text=True).strip()
    sri = subprocess.check_output(
        ["nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", digest], text=True
    ).strip()
    updated, count = re.subn(rf'("{system}" = ")sha256-[^"]+', rf'\g<1>{sri}', updated)
    if count != 1:
        sys.exit(f"Expected one hash for {system} in {package}")

with NamedTemporaryFile(mode="w", dir=package.parent, delete_on_close=False) as pending:
    pending.write(updated)
    pending.close()
    if package.read_text() != text:
        sys.exit(f"{package} changed during the update")
    Path(pending.name).chmod(package.stat().st_mode & 0o777)
    Path(pending.name).replace(package)

print(f"{pname}: {current[1]} -> {latest}")
