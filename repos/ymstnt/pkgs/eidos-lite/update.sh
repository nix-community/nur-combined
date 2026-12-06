#!/usr/bin/env nix-shell
#!nix-shell -i bash -p nix-update nix-prefetch-git curl jq python3 gnutar gzip git
set -euo pipefail

pkgdir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
nixfile="$pkgdir/default.nix"
root="$(git -C "$pkgdir" rev-parse --show-toplevel)"
attr="${UPDATE_NIX_ATTR_PATH:-eidos-lite}"
# Adjust to however your repo is evaluated (e.g. "-f default.nix")
read -ra nu_args <<< "${NIX_UPDATE_ARGS:---flake}"
# Location of Cargo.lock inside the upstream source tree
cargo_lock_path="${CARGO_LOCK_PATH:-Cargo.lock}"

nix_update() { (cd "$root" && nix-update "${nu_args[@]}" "$attr" "$@"); }

current=$(sed -n 's/^  version = "\(.*\)";/\1/p' "$nixfile" | head -1)

latest=$(curl -fsSL ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} \
  "https://api.github.com/repos/mayneyao/eidos/releases?per_page=100" |
  jq -r '[.[] | select(.draft==false and .prerelease==false)
          | .tag_name | select(test("^lite-v[0-9]+\\.[0-9]+\\.[0-9]+$"))
          | ltrimstr("lite-v")]
         | sort_by(split(".") | map(tonumber)) | last')

if [[ -z "$latest" || "$latest" == "null" ]]; then
  echo "could not determine latest version" >&2; exit 1
fi


if [[ "${HASHES_ONLY:-}" == "1" ]]; then
  skip_to_hashes=1
fi

if [[ -z "${skip_to_hashes:-}" ]]; then
  if [[ "$latest" == "$current" ]]; then
    echo "eidos-lite already at $current"; exit 0
  fi
  echo "eidos-lite: $current -> $latest"

  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

  # 1. Fetch the new source and make sure Cargo.lock exists BEFORE modifying anything
  curl -fsSL "https://github.com/mayneyao/eidos/archive/refs/tags/lite-v${latest}.tar.gz" |
    tar -xz -C "$tmp" --strip-components=1

  if [[ ! -f "$tmp/$cargo_lock_path" ]]; then
    echo "Cargo.lock not found at $cargo_lock_path in lite-v$latest (set CARGO_LOCK_PATH)" >&2
    echo "(nothing was modified)" >&2
    exit 1
  fi

  # 2. Bump version + src hash only
  nix_update --version="$latest" --src-only

  # 3. Sync Cargo.lock
  cp "$tmp/$cargo_lock_path" "$pkgdir/Cargo.lock"
fi
# 4. Regenerate cargo outputHashes for git dependencies
python3 - "$pkgdir/Cargo.lock" "$nixfile" <<'EOF'
import json, re, subprocess, sys, tomllib

lock_path, nix_path = sys.argv[1:3]
with open(lock_path, "rb") as f:
    lock = tomllib.load(f)

hashes = {}
cache = {}
for pkg in lock.get("package", []):
    src = pkg.get("source", "")
    if not src.startswith("git+"):
        continue
    url, _, rev = src[4:].partition("#")
    url = url.split("?")[0]
    if (url, rev) not in cache:
        out = subprocess.check_output(
            ["nix-prefetch-git", "--quiet", "--url", url, "--rev", rev])
        cache[(url, rev)] = json.loads(out)["hash"]
    hashes[f"{pkg['name']}-{pkg['version']}"] = cache[(url, rev)]

body = "".join(f'      "{k}" = "{v}";\n' for k, v in sorted(hashes.items()))
block = f"    outputHashes = {{\n{body}    }};"

with open(nix_path) as f:
    text = f.read()
new, n = re.subn(r"    outputHashes = \{.*?\n    \};", lambda _: block, text,
                 count=1, flags=re.S)
if n != 1:
    sys.exit("could not find outputHashes block in default.nix")
with open(nix_path, "w") as f:
    f.write(new)
EOF

# 5. Refresh remaining hashes (pnpmDeps) without touching version/src
nix_update --version=skip
