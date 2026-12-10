# Not a dev shell (see `flake/dev/per-system/dev-shells.nix`). It exists
# because `nix run .#update` uses nixpkgs's `maintainers/scripts/update.py`,
# which runs every update script inside `nix-shell <repo-root>/shell.nix`.
#
# Ideally it stays empty and every update script declares its own dependencies.
# E.g. with `#! nix-shell -i bash -p curl jq` in a script file, or with store
# paths interpolated in Nix (`lib.getExe pkgs.jq`).
{
  pkgs ? import <nixpkgs> { },
}:

pkgs.mkShellNoCC { }
