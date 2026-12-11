url=$1
rev=$2
out=$3

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT

manifest=$(HGPLAIN=1 hg --quiet debug::clonebundle-manifest "$url")
bundleUrl=$(awk '/^  URL: / { print substr($0, 8); exit }' <<< "$manifest")
if [[ "$bundleUrl" != https://* ]]; then
  echo "Mercurial did not select an HTTPS clone bundle for $url" >&2
  exit 1
fi

certificateArgs=()
if [[ -n "${SSL_CERT_FILE:-}" ]]; then
  certificateArgs=(--ca-certificate="$SSL_CERT_FILE")
fi
bundle="$scratch/mozilla.hg"
printf '[%s] Downloading Mozilla clone bundle %s\n' "$(date -u +'%Y-%m-%dT%H:%M:%SZ')" "$bundleUrl" >&2
TZ=UTC aria2c --no-conf --console-log-level=info --continue=true --max-tries=12 --retry-wait=2 \
  --connect-timeout=15 --timeout=60 --split=1 --file-allocation=none \
  --auto-file-renaming=false --summary-interval=0 --download-result=hide \
  --dir="$scratch" --out=mozilla.hg "${certificateArgs[@]}" "$bundleUrl"

repo="$scratch/repo"
hg init "$repo"
hg --cwd "$repo" --config worker.parallel-stream-bundle-processing=true unbundle "$bundle"
rm -- "$bundle"

if ! hg --cwd "$repo" log --rev "$rev" --template '' >/dev/null 2>&1; then
  hg --cwd "$repo" pull --rev "$rev" "$url"
fi
hg --cwd "$repo" --config ui.archivemeta=false archive --type files --rev "$rev" "$out"
