#!/usr/bin/env bash
set -euo pipefail

# Custom updater for audiveris.
# Syncs version, GitHub archive hash, embedded release commit SHA in postPatch,
# and Gradle mitmCache deps.json.
# Contract:
#   --check   Read-only check; prints JSON {current, latest, has_update, notes}
#   (default) Applies update in place if outdated

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel 2>/dev/null || (cd -- "$SCRIPT_DIR/../../.." && pwd))"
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

python3 - "$REPO_ROOT" "$PKG_FILE" "$MODE" <<'PY'
import json
import os
import re
import subprocess
import sys
import urllib.request

repo_root = sys.argv[1]
pkg_file = sys.argv[2]
mode = sys.argv[3]

REPO = "Audiveris/audiveris"
TIMEOUT = 20

with open(pkg_file, "r", encoding="utf-8") as f:
    content = f.read()

ver_match = re.search(r'^\s*version\s*=\s*"([^"]+)"\s*;', content, re.M)
hash_match = re.search(r'^\s*hash\s*=\s*"(sha256-[^"]+)"\s*;', content, re.M)
commit_match = re.search(r'commandLine\s*=\s*\[\\"echo\\",\s*\\"([0-9a-f]{40})\\"\]', content)

if not (ver_match and hash_match and commit_match):
    sys.exit(f"Failed to parse version/hash/commit from {pkg_file}")

current_version = ver_match.group(1)
current_hash = hash_match.group(1)
current_commit = commit_match.group(1)


def github_json(url: str):
    headers = {
        "User-Agent": "nur-packages-updater/1.0",
        "Accept": "application/vnd.github+json",
    }
    token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
        return json.loads(resp.read().decode("utf-8"))


release = github_json(f"https://api.github.com/repos/{REPO}/releases/latest")
latest_tag = (release.get("tag_name") or "").strip()
if not latest_tag:
    sys.exit(f"Missing tag_name in GitHub release response: {release}")

has_update = latest_tag != current_version

if mode == "check":
    print(
        json.dumps(
            {
                "current": current_version,
                "latest": latest_tag,
                "has_update": has_update,
                "notes": release.get("html_url") or "",
            },
            ensure_ascii=False,
        )
    )
    sys.exit(0)

if not has_update:
    print(f"audiveris is already up to date ({current_version})")
    sys.exit(0)

# Resolve annotated or lightweight tag to the underlying commit SHA.
ref = github_json(f"https://api.github.com/repos/{REPO}/git/ref/tags/{latest_tag}")
obj = ref.get("object") or {}
if obj.get("type") == "tag" and obj.get("url"):
    tag_obj = github_json(obj["url"])
    obj = tag_obj.get("object") or {}
new_commit = (obj.get("sha") or "").strip()
if not re.fullmatch(r"[0-9a-f]{40}", new_commit):
    sys.exit(f"Failed to resolve commit SHA for tag {latest_tag}: {ref}")

archive_url = f"https://github.com/{REPO}/archive/refs/tags/{latest_tag}.tar.gz"
raw_hash = subprocess.run(
    ["nix-prefetch-url", "--unpack", "--type", "sha256", archive_url],
    capture_output=True,
    text=True,
    check=True,
).stdout.strip()
new_hash = subprocess.run(
    ["nix", "hash", "convert", "--hash-algo", "sha256", "--to", "sri", raw_hash],
    capture_output=True,
    text=True,
    check=True,
).stdout.strip()

updated = content
updated = updated.replace(f'version = "{current_version}";', f'version = "{latest_tag}";', 1)
updated = updated.replace(f'hash = "{current_hash}";', f'hash = "{new_hash}";', 1)
updated = updated.replace(current_commit, new_commit, 1)

if updated == content:
    sys.exit(f"Failed to apply replacements to {pkg_file}")

with open(pkg_file, "w", encoding="utf-8") as f:
    f.write(updated)

# Regenerate Gradle mitmCache deps.json using the updated derivation.
eval_expr = os.path.join(repo_root, "scripts", "eval-pkgs.nix")
update_script = subprocess.run(
    ["nix-build", eval_expr, "-A", "audiveris.mitmCache.updateScript", "--no-out-link"],
    cwd=repo_root,
    capture_output=True,
    text=True,
    check=True,
).stdout.strip()
subprocess.run([update_script], cwd=repo_root, check=True)

print(f"Updated audiveris: {current_version} -> {latest_tag} (commit {new_commit[:12]})")
PY
