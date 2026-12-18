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
  libslimbook = pkgs.callPackage ./pkgs/libslimbook { };
  python-slimbook = pkgs.callPackage ./pkgs/python-slimbook { inherit libslimbook; };
  slimbook-controlpanel = pkgs.callPackage ./pkgs/slimbook-controlpanel { inherit libslimbook; };
in
{
  # The `lib`, `modules`, and `overlays` names are special
  lib = import ./lib { inherit pkgs; }; # functions
  modules = import ./modules; # NixOS modules
  overlays = import ./overlays; # nixpkgs overlays

  inherit libslimbook python-slimbook slimbook-controlpanel;
  # Built against the default kernel, so `nix-update` and scripts/update.sh
  # can reach it. Other kernels: the overlay (linuxPackages_*) or the module.
  qc71_slimbook_laptop =
    pkgs.linuxPackages.callPackage ./pkgs/linux-packages/qc71_slimbook_laptop.nix
      { };
  slimbook-service = pkgs.callPackage ./pkgs/slimbook-service {
    inherit libslimbook python-slimbook slimbook-controlpanel;
  };
  freefem = pkgs.callPackage ./pkgs/freefem { };
}
