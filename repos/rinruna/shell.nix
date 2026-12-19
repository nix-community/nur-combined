# nixpkgs' maintainers/scripts/update.py runs every update script through
# `nix-shell $repo/shell.nix`; the Update Packages workflow depends on this file.
{ pkgs ? import <nixpkgs> { } }:
pkgs.mkShell {
  packages = with pkgs; [
    bash
    coreutils
    git
    jq
  ];
}
