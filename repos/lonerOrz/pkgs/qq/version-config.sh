set -euo pipefail

if [[ -z "${INTERNAL_VERSION:-}" ]]; then
  echo "INTERNAL_VERSION is not set, skipping version config management"
  exit 0
fi

CONFIG_PATH="${XDG_CONFIG_HOME:-$HOME/.config}/QQ/versions/config.json"
CONFIG_DIR="$(dirname "$CONFIG_PATH")"

if [[ ! -f "$CONFIG_PATH" ]]; then
  mkdir -p "$CONFIG_DIR"
else
  baseVersion=$(sed -n 's/.*"baseVersion"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$CONFIG_PATH")
  currentVersion=$(sed -n 's/.*"curVersion"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$CONFIG_PATH")

  if [[ "$baseVersion" == "$INTERNAL_VERSION" && "$currentVersion" == "$INTERNAL_VERSION" ]]; then
    echo "Version config file already up to date"
    if [[ -w "$CONFIG_PATH" ]]; then
      chmod u-w "$CONFIG_PATH"
    fi
    exit 0
  fi

  if [[ ! -w "$CONFIG_PATH" ]]; then
    chmod u+w "$CONFIG_PATH"
  fi
fi

cat >"$CONFIG_PATH" <<EOF
{
  "_comment": "Managed by the Nix package to disable in-app auto updates; do not edit. Set disableAutoUpdate = false to opt out.",
  "baseVersion": "$INTERNAL_VERSION",
  "curVersion": "$INTERNAL_VERSION",
  "buildId": "\${INTERNAL_VERSION##*-}"
}
EOF

chmod u-w "$CONFIG_PATH"
