# This file describes your repository contents.
# It should return a set of nix derivations
# and optionally the special attributes `lib`, `modules` and `overlays`.
# It should NOT import <nixpkgs>. Instead, you should take pkgs as an argument.
# Having pkgs default to <nixpkgs> is fine though, and it lets you use short
# commands such as:
#     nix-build -A mypackage

{
  pkgs ? import <nixpkgs> { },
}:
let
  obsidianPkgs = import ./pkgs/obsidian { inherit pkgs; };
in
{
  # The `lib`, `modules`, and `overlays` names are special
  lib = import ./lib { inherit pkgs; }; # functions
  modules = import ./modules; # NixOS modules
  overlays = import ./overlays; # nixpkgs overlays

  # pkgs
  inherit (import ./pkgs/litecoin { inherit pkgs; }) litecoin litecoin-cli;
  obsidian-plugins = pkgs.lib.recurseIntoAttrs obsidianPkgs.plugins;
  inherit (import ./pkgs/datamodeler { inherit pkgs; }) datamodeler;
  inherit (import ./pkgs/debmirror { inherit pkgs; }) debmirror;
  home-assistant-components = pkgs.lib.recurseIntoAttrs (
    import ./pkgs/home-assistant-components { inherit pkgs; }
  );
}
