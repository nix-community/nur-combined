import json
import re
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path
from tempfile import NamedTemporaryFile


def asset_url(template: str, version: str, suffix: str) -> str:
    return template.replace("${version}", version).replace("${package.assetSuffix}", suffix)


def url_available(url: str) -> bool:
    request = urllib.request.Request(url, method="HEAD")
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            return response.status == 200
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return False
        raise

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
candidates = []
for ref in refs.splitlines():
    match = stable.fullmatch(ref.split()[1])
    if match and match[1] not in candidates:
        candidates.append(match[1])
newer = [v for v in candidates if tuple(map(int, v.split("."))) > tuple(map(int, current[1].split(".")))]
if not newer:
    if not candidates:
        sys.exit(f"No stable {pname} tag found")
    sys.exit(0)

latest = None
urls = {}
for candidate in newer:
    candidate_urls = {
        system: asset_url(template, candidate, suffix) for system, suffix in assets.items()
    }
    if all(url_available(url) for url in candidate_urls.values()):
        latest = candidate
        urls = candidate_urls
        break
if latest is None:
    sys.exit(f"No newer {pname} release with all expected assets found")

updated = text[:current.start(1)] + latest + text[current.end(1):]
for system, url in urls.items():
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
