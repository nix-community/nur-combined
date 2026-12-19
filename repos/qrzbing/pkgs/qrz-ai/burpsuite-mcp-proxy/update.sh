#!/usr/bin/env bash
set -euo pipefail

# Custom updater for burpsuite-mcp-proxy (PortSwigger/mcp-proxy default branch).
# Syncs version, rev, GitHub archive hash, and Gradle mitmCache deps.json.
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

REPO = "PortSwigger/mcp-proxy"
TIMEOUT = 20

with open(pkg_file, "r", encoding="utf-8") as f:
    content = f.read()

ver_match = re.search(r'^\s*version\s*=\s*"([^"]+)"\s*;', content, re.M)
rev_match = re.search(r'^\s*rev\s*=\s*"([0-9a-f]{40})"\s*;', content, re.M)
hash_match = re.search(r'^\s*hash\s*=\s*"(sha256-[^"]+)"\s*;', content, re.M)

if not (ver_match and rev_match and hash_match):
    sys.exit(f"Failed to parse version/rev/hash from {pkg_file}")

current_version = ver_match.group(1)
current_rev = rev_match.group(1)
current_hash = hash_match.group(1)

prefix = current_version.split("-unstable-", 1)[0]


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


commits = github_json(f"https://api.github.com/repos/{REPO}/commits?per_page=1")
if not isinstance(commits, list) or not commits:
    sys.exit(f"Unexpected commits response for {REPO}: {commits}")

head = commits[0]
latest_rev = (head.get("sha") or "").strip()
commit_date = ((head.get("commit") or {}).get("committer") or {}).get("date") or ""
if not re.fullmatch(r"[0-9a-f]{40}", latest_rev) or len(commit_date) < 10:
    sys.exit(f"Invalid commit metadata for {REPO}: {head}")

latest_version = f"{prefix}-unstable-{commit_date[:10]}"
has_update = latest_rev != current_rev

if mode == "check":
    notes = (
        f"https://github.com/{REPO}/compare/{current_rev[:12]}...{latest_rev[:12]}"
        if has_update
        else (head.get("html_url") or "")
    )
    print(
        json.dumps(
            {
                "current": current_version,
                "latest": latest_version,
                "has_update": has_update,
                "notes": notes,
            },
            ensure_ascii=False,
        )
    )
    sys.exit(0)

if not has_update:
    print(f"burpsuite-mcp-proxy is already up to date ({current_version}, {current_rev[:12]})")
    sys.exit(0)

archive_url = f"https://github.com/{REPO}/archive/{latest_rev}.tar.gz"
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
updated = updated.replace(f'version = "{current_version}";', f'version = "{latest_version}";', 1)
updated = updated.replace(f'rev = "{current_rev}";', f'rev = "{latest_rev}";', 1)
updated = updated.replace(f'hash = "{current_hash}";', f'hash = "{new_hash}";', 1)

if updated == content:
    sys.exit(f"Failed to apply replacements to {pkg_file}")

with open(pkg_file, "w", encoding="utf-8") as f:
    f.write(updated)

eval_expr = os.path.join(repo_root, "scripts", "eval-pkgs.nix")
update_script = subprocess.run(
    ["nix-build", eval_expr, "-A", "qrzAi.burpsuite-mcp-proxy.mitmCache.updateScript", "--no-out-link"],
    cwd=repo_root,
    capture_output=True,
    text=True,
    check=True,
).stdout.strip()
subprocess.run([update_script], cwd=repo_root, check=True)

print(f"Updated burpsuite-mcp-proxy: {current_version} -> {latest_version} ({latest_rev[:12]})")
PY
