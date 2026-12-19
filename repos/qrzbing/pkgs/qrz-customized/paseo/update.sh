#!/usr/bin/env bash
set -euo pipefail

# Custom updater for paseo (official npm @getpaseo/cli release).
# Contract:
#   --check   Read-only check; prints JSON {current, latest, has_update, notes}
#   (default) Applies update in place if outdated

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel 2>/dev/null || (cd -- "$SCRIPT_DIR/../../.." && pwd))"

MODE="apply"
if [[ "${1:-}" == "--check" ]]; then
  MODE="check"
elif [[ "${1:-}" == "--apply" || -z "${1:-}" ]]; then
  MODE="apply"
else
  echo "Usage: $0 [--check|--apply]" >&2
  exit 2
fi

python3 - "$REPO_ROOT" "$SCRIPT_DIR" "$MODE" <<'PY'
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

repo_root = Path(sys.argv[1])
pkg_dir = Path(sys.argv[2])
mode = sys.argv[3]

sys.dont_write_bytecode = True
sys.path.insert(0, str(repo_root / "scripts"))
from common import ensure_tool  # noqa: E402

PKG_NAME = "@getpaseo/cli"
REGISTRY = "https://registry.npmjs.org"
TIMEOUT = 20

pkg_json_path = pkg_dir / "package.json"
lock_json_path = pkg_dir / "package-lock.json"
filter_script_path = pkg_dir / "filter-lock.py"
default_nix_path = pkg_dir / "default.nix"

manifest = json.loads(pkg_json_path.read_text(encoding="utf-8"))
current_version = manifest.get("dependencies", {}).get(PKG_NAME, "").strip()
if not current_version:
    sys.exit(f"Failed to read {PKG_NAME} version from {pkg_json_path}")

req = urllib.request.Request(
    f"{REGISTRY}/{PKG_NAME}/latest",
    headers={
        "User-Agent": "nur-packages-updater/1.0",
        "Accept": "application/json",
    },
)
with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
    meta = json.loads(resp.read().decode("utf-8"))

latest_version = (meta.get("version") or "").strip()
if not latest_version:
    sys.exit(f"Missing version in npm registry response for {PKG_NAME}")

has_update = latest_version != current_version

if mode == "check":
    print(
        json.dumps(
            {
                "current": current_version,
                "latest": latest_version,
                "has_update": has_update,
                "notes": f"https://www.npmjs.com/package/{PKG_NAME}/v/{latest_version}",
            },
            ensure_ascii=False,
        )
    )
    sys.exit(0)

if not has_update:
    print(f"paseo is already up to date ({current_version})")
    sys.exit(0)

nix_text = default_nix_path.read_text(encoding="utf-8")
hash_match = re.search(r'^\s*npmDepsHash\s*=\s*"(sha256-[^"]+)"\s*;', nix_text, re.M)
if not hash_match:
    sys.exit(f"Failed to parse npmDepsHash from {default_nix_path}")
current_hash = hash_match.group(1)

npm_bin = ensure_tool("npm", "nodejs")
prefetch_bin = ensure_tool("prefetch-npm-deps", "prefetch-npm-deps")

with tempfile.TemporaryDirectory(prefix="nur-paseo-update-") as tmp:
    tmp_path = Path(tmp)
    new_manifest = json.loads(json.dumps(manifest))
    new_manifest["dependencies"][PKG_NAME] = latest_version

    tmp_pkg_json = tmp_path / "package.json"
    tmp_pkg_json.write_text(json.dumps(new_manifest, indent=2) + "\n", encoding="utf-8")
    shutil.copy2(filter_script_path, tmp_path / "filter-lock.py")

    env = os.environ.copy()
    npm_dir = str(Path(npm_bin).parent)
    env["PATH"] = os.pathsep.join([npm_dir, env.get("PATH", "")])
    env["HOME"] = str(tmp_path)
    env["npm_config_update_notifier"] = "false"

    subprocess.run(
        [
            npm_bin,
            "install",
            "--package-lock-only",
            "--omit=dev",
            "--ignore-scripts",
            "--no-audit",
            "--no-fund",
            f"--registry={REGISTRY}",
            "--cache",
            str(tmp_path / "npm-cache"),
        ],
        cwd=tmp_path,
        env=env,
        check=True,
    )

    subprocess.run(
        [sys.executable, str(tmp_path / "filter-lock.py")],
        cwd=tmp_path,
        env=env,
        check=True,
    )

    tmp_lock_json = tmp_path / "package-lock.json"
    prefetch_res = subprocess.run(
        [prefetch_bin, str(tmp_lock_json)],
        cwd=tmp_path,
        env=env,
        capture_output=True,
        text=True,
        check=True,
    )
    hash_lines = [line.strip() for line in prefetch_res.stdout.splitlines() if line.strip()]
    new_hash = hash_lines[-1] if hash_lines else ""
    if not re.fullmatch(r"sha256-[A-Za-z0-9+/]+={0,2}", new_hash):
        sys.exit(f"Unexpected prefetch-npm-deps output:\n{prefetch_res.stdout}\n{prefetch_res.stderr}")

    updated_nix = nix_text.replace(
        f'npmDepsHash = "{current_hash}";',
        f'npmDepsHash = "{new_hash}";',
        1,
    )
    if updated_nix == nix_text and new_hash != current_hash:
        sys.exit(f"Failed to replace npmDepsHash in {default_nix_path}")

    shutil.copy2(tmp_pkg_json, pkg_json_path)
    shutil.copy2(tmp_lock_json, lock_json_path)
    default_nix_path.write_text(updated_nix, encoding="utf-8")

print(f"Updated paseo: {current_version} -> {latest_version}")
PY
