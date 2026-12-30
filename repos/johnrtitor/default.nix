# This file describes your repository contents.
# It should return a set of nix derivations
# and optionally the special attributes `lib`, `overlays`,
# `nixosModules`, `homeModules`, `darwinModules` and `flakeModules`.
# It should NOT import <nixpkgs>. Instead, you should take pkgs as an argument.
# Having pkgs default to <nixpkgs> is fine though, and it lets you use short
# commands such as:
#     nix-build -A mypackage

{ pkgs ? import <nixpkgs> { } }:

{
  # The `lib`, `overlays`, `nixosModules`, `homeModules`,
  # `darwinModules` and `flakeModules` names are special
  lib = import ./lib { inherit pkgs; }; # functions
  nixosModules = import ./nixos-modules; # NixOS modules
  # homeModules = { }; # Home Manager modules
  # darwinModules = { }; # nix-darwin modules
  # flakeModules = { }; # flake-parts modules
  overlays = import ./overlays; # nixpkgs overlays

  rust-anything = pkgs.callPackage ./pkgs/rust-anything { };
  rscode = pkgs.callPackage ./pkgs/rscode { };
  opera = pkgs.callPackage ./pkgs/opera { };
  microcode-amd-platomav = pkgs.callPackage ./pkgs/microcode-amd-platomav { };
  plasma-xdg-menu-schemas = pkgs.callPackage ./pkgs/plasma-xdg-menu-schemas { };
  chrome-devtools-mcp = pkgs.callPackage ./pkgs/chrome-devtools-mcp { };
}
