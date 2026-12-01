# This file describes your repository contents.
# It should return a set of nix derivations
# and optionally the special attributes `lib`, `modules` and `overlays`.
# It should NOT import <nixpkgs>. Instead, you should take pkgs as an argument.
# Having pkgs default to <nixpkgs> is fine though, and it lets you use short
# commands such as:
#     nix-build -A mypackage

{ pkgs ? import <nixpkgs> { config.allowUnfree = true; } }:

let
  # NUR reads this file in more than one mode, and only one of them has a
  # package set (see pkgs/default.nix).  Every special attribute below must
  # therefore be readable *without* `pkgs`, while the package attributes come
  # from ./pkgs, which is the single place allowed to look at it.
  modules = import ./modules;
in
{
  # The `lib`, `modules`, and `overlays` names are special for NUR.
  lib = import ./lib { inherit pkgs; }; # functions
  inherit modules; # NixOS modules, the historical NUR name
  overlays = import ./overlays; # nixpkgs overlays

  # The same module set under the names the NUR flake output and flake consumers
  # use: `nur.repos.laishulu.modules.nixos.<name>` reads `nixosModules` (falling
  # back to `modules`), and `inputs.laishulu.nixosModules.<name>` is the plain
  # flake route.  Publishing both keeps every entry point on one definition.
  nixosModules = modules;

  # No Home Manager / nix-darwin / flake-parts modules in this repository.
  # Declared empty on purpose: NUR falls back to `modules` for the Home Manager
  # class as well (`r.homeModules or r.modules`), which would publish this
  # *NixOS* module as `nur.repos.laishulu.modules.homeManager.cmcc-jtydn-usb` and
  # break anyone who imported it there.
  homeModules = { };
  darwinModules = { };
  flakeModules = { };
}
// import ./pkgs { inherit pkgs; }
