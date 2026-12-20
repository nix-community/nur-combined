#!/usr/bin/env bash
set -euo pipefail

# Custom updater for wpsoffice-365 (queries official WPS 365 download API).
# Contract:
#   --check   Read-only check; prints JSON {current, latest, has_update, notes}
#   (default) Applies update in place to default.nix if outdated

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PKG_FILE="$SCRIPT_DIR/default.nix"

MODE="apply"
if [[ "${1:-}" == "--check" ]]; then
  MODE="check"
elif [[ "${1:-}" == "--apply" || -z "${1:-}" ]]; then
  MODE="apply"
else
  echo "Usage: $0 [--check|--apply]" >&2
  exit 2
fi

python3 - "$PKG_FILE" "$MODE" <<'PY'
import json
import re
import subprocess
import sys
import urllib.parse
import urllib.request

pkg_file = sys.argv[1]
mode = sys.argv[2]

API_URL = "https://plus.wps.cn/ops/opsd/api/v1/policy?window_key=wps365_download_pc_muti"
ALLOWED_HOST_SUFFIXES = (".wpscdn.cn",)
ARCH_MAP = {
    "x86_64-linux": ("X64", "x86_64"),
    "aarch64-linux": ("ARM64", "aarch64"),
}
TIMEOUT = 20

with open(pkg_file, "r", encoding="utf-8") as f:
    content = f.read()

ver_match = re.search(r'^\s*version\s*=\s*"([^"]+)"\s*;', content, re.M)
if not ver_match:
    sys.exit(f"Failed to parse version from {pkg_file}")
current_version = ver_match.group(1)

current_sources = {}
for system in ARCH_MAP:
    block_match = re.search(
        rf"{re.escape(system)}\s*=\s*fetchurl\s*\{{(.*?)\}};",
        content,
        re.S,
    )
    if not block_match:
        sys.exit(f"Failed to parse {system} fetchurl block from {pkg_file}")
    block = block_match.group(1)
    url_m = re.search(r'url\s*=\s*"([^"]+)"\s*;', block)
    hash_m = re.search(r'hash\s*=\s*"([^"]+)"\s*;', block)
    if not (url_m and hash_m):
        sys.exit(f"Failed to parse url/hash for {system} from {pkg_file}")
    current_sources[system] = {"url": url_m.group(1), "hash": hash_m.group(1)}

req = urllib.request.Request(API_URL, headers={"User-Agent": "nur-packages-updater/1.0"})
with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
    payload = json.loads(resp.read().decode("utf-8"))

download_entries = None
for item in payload.get("data") or []:
    if item.get("key") == "downloadcontent":
        download_entries = json.loads(item["value"])
        break

if not isinstance(download_entries, list):
    sys.exit(f"Unexpected WPS 365 policy API response: missing downloadcontent")

links_by_arch = {}
for entry in download_entries:
    for link_obj in entry.get("links") or []:
        arch = link_obj.get("arch")
        pkgs = link_obj.get("packageList") or []
        deb_link = next(
            (p.get("link") for p in pkgs if (p.get("type") or "").lower() == "deb" and p.get("link")),
            pkgs[0].get("link") if pkgs else None,
        )
        if arch and deb_link:
            links_by_arch[arch] = deb_link.strip()

new_urls = {}
versions_found = set()
for system, (api_arch, _) in ARCH_MAP.items():
    url = links_by_arch.get(api_arch)
    if not url:
        sys.exit(f"Missing {api_arch} deb download URL in WPS 365 API response")
    parsed = urllib.parse.urlparse(url)
    host = (parsed.hostname or "").lower()
    if parsed.scheme != "https" or not any(
        host == s.lstrip(".") or host.endswith(s) for s in ALLOWED_HOST_SUFFIXES
    ):
        sys.exit(f"Refusing untrusted download URL for {system}: {url}")
    vm = re.search(r"wps-office_(\d+(?:\.\d+)+)", parsed.path)
    if not vm:
        sys.exit(f"Could not extract version from WPS 365 URL: {url}")
    versions_found.add(vm.group(1))
    new_urls[system] = url

if len(versions_found) != 1:
    sys.exit(f"Inconsistent WPS 365 versions across architectures: {sorted(versions_found)}")

latest_version = next(iter(versions_found))
has_update = (latest_version != current_version) or any(
    new_urls[s] != current_sources[s]["url"] for s in ARCH_MAP
)

if mode == "check":
    print(
        json.dumps(
            {
                "current": current_version,
                "latest": latest_version,
                "has_update": has_update,
                "notes": "",
            },
            ensure_ascii=False,
        )
    )
    sys.exit(0)

if not has_update:
    print(f"wpsoffice-365 is already up to date ({current_version})")
    sys.exit(0)

new_hashes = {}
for system, (_, name_arch) in ARCH_MAP.items():
    url = new_urls[system]
    if url == current_sources[system]["url"]:
        new_hashes[system] = current_sources[system]["hash"]
        continue
    res = subprocess.run(
        [
            "nix",
            "store",
            "prefetch-file",
            "--json",
            "--name",
            f"wpsoffice-365-{latest_version}-{name_arch}.deb",
            url,
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    new_hashes[system] = json.loads(res.stdout)["hash"]

updated = content
updated = updated.replace(
    f'version = "{current_version}";',
    f'version = "{latest_version}";',
    1,
)
for system in ARCH_MAP:
    updated = updated.replace(
        f'url = "{current_sources[system]["url"]}";',
        f'url = "{new_urls[system]}";',
        1,
    )
    updated = updated.replace(
        f'hash = "{current_sources[system]["hash"]}";',
        f'hash = "{new_hashes[system]}";',
        1,
    )

if updated == content:
    sys.exit(f"Failed to apply replacements to {pkg_file}")

with open(pkg_file, "w", encoding="utf-8") as f:
    f.write(updated)

print(f"Updated wpsoffice-365: {current_version} -> {latest_version}")
PY
