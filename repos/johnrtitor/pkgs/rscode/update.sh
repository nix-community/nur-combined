#!/usr/bin/env nix-shell
#!nix-shell -i bash -p bash coreutils curl jq gnused nix nix-update common-updater-scripts
set -euo pipefail

pkg_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
sources_file="$pkg_dir/sources.json"

github() {
  curl -fsSL ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} "https://api.github.com/repos/$1"
}

latestVersion=$(github rokartur/rscode/releases/latest | jq -er '.tag_name | ltrimstr("v")')
currentVersion=$(jq -r '.version' "$sources_file")

echo "latest  version: $latestVersion"
echo "current version: $currentVersion"

if [[ "${UPDATE_NIX_FORCE:-}" != "1" && "$latestVersion" == "$currentVersion" ]]; then
  echo "package is up-to-date"
  exit 0
fi

rev=$(github "rokartur/rscode/commits/v$latestVersion" | jq -er '.sha')
port="https://raw.githubusercontent.com/rokartur/rscode/v$latestVersion/port"
vscode="https://raw.githubusercontent.com/microsoft/vscode/${latestVersion%.*}"

# Update rscode source
rscode_prefetch=$(nix --extra-experimental-features 'nix-command flakes' store prefetch-file --unpack --json \
  "https://github.com/rokartur/rscode/archive/v${latestVersion}.tar.gz" | jq -r '.hash')
vscode_prefetch=$(nix --extra-experimental-features 'nix-command flakes' store prefetch-file --unpack --json \
  "https://github.com/microsoft/vscode/archive/refs/tags/${latestVersion%.*}.tar.gz" | jq -r '.hash')

tmp=$(mktemp)
jq \
  --arg version "$latestVersion" \
  --arg rev "v$latestVersion" \
  --arg rscodeHash "$rscode_prefetch" \
  --arg vscodeRev "${latestVersion%.*}" \
  --arg vscodeHash "$vscode_prefetch" \
  '.version=$version | .rscode.rev=$rev | .rscode.hash=$rscodeHash | .vscode.rev=$vscodeRev | .vscode.hash=$vscodeHash' \
  "$sources_file" > "$tmp"
mv "$tmp" "$sources_file"

# TSRS + extensions (linux targets)
tsrsVersion=$(curl -fsSL "$port/tools/tsrs/package.ts" | sed -nE "s/^const version = '(.*)';$/\1/p")
extensions=$(
  curl -fsSL "$vscode/product.json" "$port/product.json" \
    | jq -r '(.builtInExtensions // .portBuiltInExtensions)[] | "\(.name) \(.version)"'
)

collect_platform() {
  local target="$1" tsrsTarget="$2" name version api release hash
  {
    curl -fsSL "https://registry.npmjs.org/@tsrs/$tsrsTarget/$tsrsVersion" \
      | jq '{ tsrs: (.dist | { url: .tarball, hash: .integrity }) }'
    while read -r name version; do
      api="https://open-vsx.org/api/${name/.//}"
      release=$(curl -fsSL "$api/$target/$version" 2> /dev/null || curl -fsSL "$api/$version")
      hash=$(curl -fsSL "$(jq -er '.files.sha256' <<< "$release")" | cut -d ' ' -f1)
      hash=$(nix hash convert --hash-algo sha256 --to sri "$hash")
      jq --arg name "$name-$version.vsix" --arg hash "$hash" '{ $name, url: .files.download, $hash }' <<< "$release"
    done <<< "$extensions" | jq -s '{ extensions: . }'
  } | jq -s add
}

linuxX64=$(collect_platform linux-x64 linux-x64-gnu)
linuxArm64=$(collect_platform linux-arm64 linux-arm64-gnu)

tmp=$(mktemp)
jq \
  --arg tsrsVersion "$tsrsVersion" \
  --argjson x64 "$linuxX64" \
  --argjson arm64 "$linuxArm64" \
  '.tsrs.version=$tsrsVersion
   | .tsrs["x86_64-linux"]=$x64.tsrs
   | .tsrs["aarch64-linux"]=$arm64.tsrs
   | .extensions["x86_64-linux"]=$x64.extensions
   | .extensions["aarch64-linux"]=$arm64.extensions' \
  "$sources_file" > "$tmp"
mv "$tmp" "$sources_file"

echo "Updated sources.json for rscode $latestVersion"
echo "NOTE: cargoHash and pnpm hashes may still need refresh (run nix build / nix-update as needed)."
