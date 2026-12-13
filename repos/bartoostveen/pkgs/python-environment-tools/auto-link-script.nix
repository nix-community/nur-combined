{
  lib,
  writeShellScriptBin,
  python-environment-tools,
}:

writeShellScriptBin "auto-link" ''
  set -euo pipefail

  # Extension roots, most common first
  roots=(
    "$HOME/.vscode/extensions"                  # VS Code
    "$HOME/.vscode-insiders/extensions"         # VS Code Insiders
    "$HOME/.vscode-oss/extensions"              # VSCodium / Code - OSS
    "$HOME/.vscodium/extensions"                # some VSCodium builds
    "$HOME/.vscode-server/extensions"           # VS Code Remote
    "$HOME/.vscode-server-insiders/extensions"
    "$HOME/.vscodium-server/extensions"         # VSCodium Remote
    "$HOME/.cursor/extensions"                  # Cursor
    "$HOME/.windsurf/extensions"                # Windsurf
    "$HOME/.antigravity/extensions"             # Antigravity
    "$HOME/.kiro/extensions"                    # Kiro
    "$HOME/.positron/extensions"                # Positron
    "$HOME/.devin/extensions"                   # Devin / Windsurf (newer)
    "''${XDG_DATA_HOME:-$HOME/.local/share}/code-server/extensions"  # code-server
  )

  shopt -s nullglob

  for root in "''${roots[@]}"; do
    [ -d "$root" ] || continue
    for d in "$root"/ms-python.python-* "$root"/ms-python.vscode-python-envs-*; do
      [ -d "$d" ] || continue
      target="$d/python-env-tools/bin/pet"

      # Leave real binaries alone (platform-specific builds ship their own);
      # only create or refresh when missing or when it's one of our symlinks.
      if [ -e "$target" ] && [ ! -L "$target" ]; then
        continue
      fi

      mkdir -p "$(dirname "$target")"
      ln -sfn "${lib.getExe python-environment-tools}" "$target"
      echo "linked $target"
    done
  done
''
