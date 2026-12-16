#!/usr/bin/env bash
set -euo pipefail

# PiG builds through the recipe upstream keeps in its own repository
# (nix/package.nix) and is tracked from its default branch, so the pin is the
# commit, its date and the source hash. `nix-update` cannot move it: the version
# lives in the fetched source, not in this repository. This updater rewrites the
# three lines it owns.
pkg_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
nix_file="$pkg_dir/default.nix"
upstream="MichaelKinsy/PiG"

for command in curl python3 nix; do
  command -v "$command" >/dev/null || { echo "Required command not found: $command" >&2; exit 1; }
done

curl_args=(--fail --silent --show-error --location --retry 3
  --header 'Accept: application/vnd.github+json')
if [[ -n "${GITHUB_TOKEN:-}" ]]; then
  curl_args+=(--header "Authorization: Bearer ${GITHUB_TOKEN}")
fi

# The default branch head and the date it carries: the date is the only thing
# that distinguishes one unreleased commit from another in the version.
head="$(curl "${curl_args[@]}" "https://api.github.com/repos/${upstream}/commits/main" \
  | python3 -c 'import json,sys; c=json.load(sys.stdin); print(c["sha"], c["commit"]["committer"]["date"][:10])')"
read -r revision date <<<"$head"
[[ "$revision" =~ ^[0-9a-f]{40}$ && "$date" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || {
  echo "pig: unexpected upstream commit data: $head" >&2
  exit 1
}

current="$(sed -n 's/^  rev = "\(.*\)";$/\1/p' "$nix_file")"
current_date="$(sed -n 's/^  date = "\(.*\)";$/\1/p' "$nix_file")"
[[ -n "$current" && -n "$current_date" ]] || {
  echo "Cannot read the pinned pig commit from $nix_file" >&2
  exit 1
}

if [[ "$revision" == "$current" ]]; then
  echo "pig is up to date ($current_date, ${current:0:7})"
  exit 0
fi
if [[ "$date" < "$current_date" ]]; then
  echo "pig: upstream main head ($date) is older than the pinned $current_date; not going backwards" >&2
  exit 1
fi

# fetchTarball wants the hash of the unpacked tree, which is what --unpack
# reports; a plain file hash would not match.
hash="$(nix store prefetch-file --unpack --json \
  "https://github.com/${upstream}/archive/${revision}.tar.gz" \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["hash"])')"
if [[ ! "$hash" =~ ^sha256-[A-Za-z0-9+/]{43}=$ ]]; then
  echo "pig: unexpected source hash: $hash" >&2
  exit 1
fi

rewrite_pin() { # rev date sourceHash vendorHash
  REVISION=$1 DATE=$2 HASH=$3 VENDORHASH=$4 TARGET="$nix_file" python3 - <<'PYEOF'
import os
import re
from pathlib import Path

target = Path(os.environ["TARGET"])
text = target.read_text()

replacements = (
    (r"(?m)^  rev = \"[^\"]+\";$", f'  rev = "{os.environ["REVISION"]}";'),
    (r"(?m)^  date = \"[^\"]+\";$", f'  date = "{os.environ["DATE"]}";'),
    (r"(?m)^  vendorHash = \"[^\"]+\";$", f'  vendorHash = "{os.environ["VENDORHASH"]}";'),
    (r"(?m)^    sha256 = \"[^\"]+\";$", f'    sha256 = "{os.environ["HASH"]}";'),
)
for pattern, replacement in replacements:
    text, count = re.subn(pattern, replacement, text)
    if count != 1:
        raise SystemExit(f"Unexpected rewrite count for {pattern!r}: {count}")

target.write_text(text)
PYEOF
}

# Upstream's own nix/package.nix carries a vendorHash that lags behind their
# go.mod/go.sum bumps, so ask Nix for the module cache hash of this commit: build
# with a placeholder and read the hash from the mismatch report.
fake_hash="sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
rewrite_pin "$revision" "$date" "$hash" "$fake_hash"

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
if nix build --no-link --no-write-lock-file .#pig >"$log" 2>&1; then
  echo "pig: build with a placeholder vendorHash succeeded unexpectedly" >&2
  exit 1
fi
vendor="$(python3 - "$log" <<'PYEOF'
import re
import sys

text = open(sys.argv[1], encoding="utf-8", errors="replace").read()
found = set(re.findall(r"got:\s+(sha256-[A-Za-z0-9+/]{43}=)", text))
print(found.pop() if len(found) == 1 else "")
PYEOF
)"
if [[ ! "$vendor" =~ ^sha256-[A-Za-z0-9+/]{43}=$ ]]; then
  echo "pig: could not determine the Go module hash for $revision" >&2
  tail -20 "$log" >&2
  exit 1
fi
rewrite_pin "$revision" "$date" "$hash" "$vendor"

echo "Updated pig to ${revision:0:7} ($date)"
