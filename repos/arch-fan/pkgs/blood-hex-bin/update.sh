package_file="$1"

# The betas are not GitHub releases: this is the feed the app updates from.
read -r version sha256 revoked < <(
  curl -fsSL https://anoma.ly/release/hex/desktop/beta.json |
    jq -r '
      .release
      | .version as $version
      | [
          $version,
          .targets["linux-x64-tar"].sha256,
          ((.revoked_versions // []) | index($version) != null)
        ]
      | @tsv
    '
)

if [[ $revoked == true ]]; then
  echo "blood-hex $version is revoked upstream, not updating" >&2
  exit 0
fi

VERSION="$version" \
SHA256="$sha256" \
perl -0pi -e '
  s{version = "[^"]+";}{version = "$ENV{VERSION}";};
  s{sha256 = "[^"]+";}{sha256 = "$ENV{SHA256}";};
' "$package_file"
