cd "$(git rev-parse --show-toplevel)/by-name/sc/scarletnx"
repo=scarletnx/ScarletNX
tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT
git clone --depth 1 --branch main --no-checkout "https://github.com/$repo.git" "$tmp_dir/source"
rev=$(git -C "$tmp_dir/source" rev-parse HEAD)
timestamp=$(git -C "$tmp_dir/source" show -s --format=%ct HEAD)
date=$(date -u --date="@$timestamp" +%F)
source=$(nix store prefetch-file --json --unpack "https://codeload.github.com/$repo/tar.gz/$rev")
hash=$(jq -er '.hash' <<< "$source")
source_path=$(jq -er '.storePath' <<< "$source")
deps_file="$tmp_dir/deps.json"
python3 update-deps.py "$source_path/cpmfile.json" > "$deps_file"
sed -i -E \
  -e "s|^  rev = \".*\";|  rev = \"$rev\";|" \
  -e "s|^  version = \".*\";|  version = \"0-unstable-$date\";|" \
  -e "s|^    hash = \".*\";|    hash = \"$hash\";|" package.nix
cp "$deps_file" deps.json
nixfmt package.nix
