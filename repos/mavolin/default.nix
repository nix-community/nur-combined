# This file describes your repository contents.
# It should return a set of nix derivations
# and optionally the special attributes `lib`, `overlays`,
# `nixosModules`, `homeModules`, `darwinModules` and `flakeModules`.
# It should NOT import <nixpkgs>. Instead, you should take pkgs as an argument.
# Having pkgs default to <nixpkgs> is fine though, and it lets you use short
# commands such as:
#     nix-build -A mypackage

{
  pkgs ? import <nixpkgs> { },
}:
let
  packages = import ./pkgs { inherit pkgs; };
in
packages
// {
  lib = import ./lib { inherit (pkgs) lib; };
  nixosModules = import ./nixos-modules { inherit (pkgs) lib; };
  homeModules = import ./home-modules { inherit (pkgs) lib; };
  overlays = import ./overlays;
}
