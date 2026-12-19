#!/usr/bin/env bash
set -euo pipefail

# Custom updater for lanxin (queries official Lanxin upgrade API).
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
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import urllib.parse
import urllib.request

pkg_file = sys.argv[1]
mode = sys.argv[2]

API_BASE = "https://eg-mgmt.lanxin.cn/lx_upgrade"
ALLOWED_HOST_SUFFIXES = (".qianxin.com", ".lanxin.cn")
TIMEOUT = 20

with open(pkg_file, "r", encoding="utf-8") as f:
    content = f.read()

ver_match = re.search(r'^\s*version\s*=\s*"([^"]+)"\s*;', content, re.M)
url_match = re.search(r'^\s*url\s*=\s*"([^"]+)"\s*;', content, re.M)
hash_match = re.search(r'^\s*hash\s*=\s*"([^"]+)"\s*;', content, re.M)

if not (ver_match and url_match and hash_match):
    sys.exit(f"Failed to parse version/url/hash from {pkg_file}")

current_version = ver_match.group(1)
current_url = url_match.group(1)
current_hash = hash_match.group(1)


def fetch_json(url: str):
    req = urllib.request.Request(url, headers={"User-Agent": "nur-packages-updater/1.0"})
    with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
        return json.loads(resp.read().decode("utf-8"))


tags_resp = fetch_json(f"{API_BASE}/tags?app_id=lanxin.linux&platform=14")
if tags_resp.get("code") != 0 or not tags_resp.get("data"):
    sys.exit(f"Unexpected tags response from Lanxin API: {tags_resp}")

tags = tags_resp["data"][0].get("tags") or []
x86_tag = None
for t in tags:
    if "x86" in t.lower():
        x86_tag = t
        break

if x86_tag is None:
    sys.exit(f"Could not find x86 tag in Lanxin API tags: {tags}")

# Official download page double-encodes the tag query parameter.
encoded_tag = urllib.parse.quote(urllib.parse.quote(x86_tag, safe=""), safe="")
pkg_resp = fetch_json(
    f"{API_BASE}/package?app_id=lanxin.linux&platform=14&type=1&tag={encoded_tag}"
)
if pkg_resp.get("code") != 0 or not pkg_resp.get("data"):
    sys.exit(f"Unexpected package response from Lanxin API: {pkg_resp}")

pkg_data = pkg_resp["data"][0]
new_url = (pkg_data.get("package_url") or "").strip()
api_version = (pkg_data.get("version") or "").strip()
expected_md5 = (pkg_data.get("md5") or "").strip().lower()
update_msg = (pkg_data.get("update_msg") or "").strip()

if not new_url:
    sys.exit(f"Missing package_url in Lanxin API response: {pkg_data}")

parsed_url = urllib.parse.urlparse(new_url)
host = (parsed_url.hostname or "").lower()
if parsed_url.scheme != "https" or not any(
    host == s.lstrip(".") or host.endswith(s) for s in ALLOWED_HOST_SUFFIXES
):
    sys.exit(f"Refusing untrusted download URL from Lanxin API: {new_url}")

# Compare by download URL (each release has a unique UUID .deb URL, whereas
# API version string format like 9.10.0-13166 differs from deb control Version
# like 9.10.0.113166).
has_update = new_url != current_url
latest_display = api_version if has_update else current_version

if mode == "check":
    print(
        json.dumps(
            {
                "current": current_version,
                "latest": latest_display,
                "has_update": has_update,
                "notes": update_msg.splitlines()[0] if (has_update and update_msg) else "",
            },
            ensure_ascii=False,
        )
    )
    sys.exit(0)

if not has_update:
    print(f"lanxin is already up to date ({current_version})")
    sys.exit(0)

with tempfile.TemporaryDirectory() as tmpdir:
    deb_path = os.path.join(tmpdir, os.path.basename(parsed_url.path) or "lanxin.deb")
    req = urllib.request.Request(new_url, headers={"User-Agent": "nur-packages-updater/1.0"})
    md5 = hashlib.md5()
    with urllib.request.urlopen(req, timeout=300) as resp, open(deb_path, "wb") as out:
        while True:
            chunk = resp.read(1024 * 1024)
            if not chunk:
                break
            out.write(chunk)
            md5.update(chunk)

    actual_md5 = md5.hexdigest().lower()
    if expected_md5 and actual_md5 != expected_md5:
        sys.exit(f"MD5 mismatch for {new_url}: expected {expected_md5}, got {actual_md5}")

    # Prefer the deb control Version (matches existing convention like 9.10.0.113166).
    deb_version = ""
    try:
        res = subprocess.run(
            ["dpkg-deb", "-f", deb_path, "Version"],
            capture_output=True,
            text=True,
            check=True,
        )
        deb_version = res.stdout.strip()
    except (FileNotFoundError, subprocess.CalledProcessError):
        pass

    final_version = deb_version or api_version
    if not final_version:
        sys.exit("Could not determine new version for lanxin")

    sri_hash = subprocess.run(
        ["nix", "hash", "file", "--sri", "--type", "sha256", deb_path],
        capture_output=True,
        text=True,
        check=True,
    ).stdout.strip()

updated = content
updated = updated.replace(f'version = "{current_version}";', f'version = "{final_version}";', 1)
updated = updated.replace(f'url = "{current_url}";', f'url = "{new_url}";', 1)
updated = updated.replace(f'hash = "{current_hash}";', f'hash = "{sri_hash}";', 1)

if updated == content:
    sys.exit(f"Failed to apply replacements to {pkg_file}")

with open(pkg_file, "w", encoding="utf-8") as f:
    f.write(updated)

print(f"Updated lanxin: {current_version} -> {final_version}")
PY
