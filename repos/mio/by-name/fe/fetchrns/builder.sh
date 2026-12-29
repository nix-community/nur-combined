set -euo pipefail

echo "fetchrns: fetching $url ($rev)"

export HOME="$TMPDIR/home"
export GIT_TERMINAL_PROMPT=0
export SSL_CERT_FILE="$certFile"
mkdir -p "$HOME"

# git-remote-rns reads its Reticulum config from a directory containing a
# file named "config", selected by RNS_CONFIG.
rnsConfigDir="$TMPDIR/rns-config"
mkdir -p "$rnsConfigDir"
if [ -n "${reticulumConfigPath:-}" ]; then
  if [ -d "$reticulumConfigPath" ]; then
    cp -r "$reticulumConfigPath"/. "$rnsConfigDir"/
  else
    cp "$reticulumConfigPath" "$rnsConfigDir/config"
  fi
else
  printf '%s\n' "$reticulumConfigText" > "$rnsConfigDir/config"
fi
export RNS_CONFIG="$rnsConfigDir"

repo="$TMPDIR/repo"
fetched=
attempt=1
while [ "$attempt" -le "$fetchAttempts" ]; do
  echo "fetchrns: attempt $attempt/$fetchAttempts"
  rm -rf "$repo"
  git init -q "$repo"
  git -C "$repo" remote add origin "$url"

  if timeout "$fetchTimeout" git -C "$repo" fetch --progress origin "$rev"; then
    git -c advice.detachedHead=false -C "$repo" checkout -q FETCH_HEAD
    fetched=1
    break
  fi

  echo "fetchrns: attempt $attempt failed" >&2
  attempt=$((attempt + 1))
  sleep 2
done

if [ -z "$fetched" ]; then
  echo "fetchrns: failed to fetch $url $rev after $fetchAttempts attempts" >&2
  exit 1
fi

echo "fetchrns: checked out $(git -C "$repo" rev-parse HEAD)"

mkdir -p "$out"
git -C "$repo" archive --format=tar HEAD | tar -x -C "$out"

cd "$out"
eval "$postFetch"
