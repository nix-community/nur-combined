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
  pg0 = pkgs.callPackage ./pkgs/pg0 { };
in
{
  # The `lib`, `overlays`, `nixosModules`, `homeModules`,
  # `darwinModules` and `flakeModules` names are special
  lib = import ./lib { inherit pkgs; }; # functions
  nixosModules = import ./nixos-modules; # NixOS modules
  # homeModules = { }; # Home Manager modules
  # darwinModules = { }; # nix-darwin modules
  # flakeModules = { }; # flake-parts modules
  overlays = import ./overlays; # nixpkgs overlays

  lain-kde-splashscreen = pkgs.callPackage ./pkgs/lain-kde-splashscreen { };
  artmatic = pkgs.callPackage ./pkgs/artmatic { };
  luker = pkgs.callPackage ./pkgs/luker { };
  marmota-vehicle-tester = pkgs.callPackage ./pkgs/marmota-vehicle-tester { };
  xmcl = pkgs.callPackage ./pkgs/xmcl { };
  xmcl-bin = pkgs.callPackage ./pkgs/xmcl-bin { };
  sabaki = pkgs.callPackage ./pkgs/sabaki { };
  savedesktop = pkgs.callPackage ./pkgs/savedesktop { };
  unreal-gold = pkgs.callPackage ./pkgs/unreal-gold { };
  follow = pkgs.callPackage ./pkgs/follow { };
  super-productivity = pkgs.callPackage ./pkgs/super-productivity { };
  wiliwili = pkgs.callPackage ./pkgs/wiliwili { };
  sunloginclient = pkgs.callPackage ./pkgs/sunloginclient { };
  nutstore = pkgs.callPackage ./pkgs/nutstore { };
  gstarcad = pkgs.callPackage ./pkgs/gstarcad { };
  edrawmax = pkgs.callPackage ./pkgs/edrawmax { };
  mindmaster = pkgs.callPackage ./pkgs/mindmaster { };
  yozo-office = pkgs.callPackage ./pkgs/yozo-office { };
  workbuddy = pkgs.callPackage ./pkgs/workbuddy { };
  workbuddy-macos = pkgs.callPackage ./pkgs/workbuddy-macos { };
  orca = pkgs.callPackage ./pkgs/orca { };
  computer-use-linux = pkgs.callPackage ./pkgs/computer-use-linux { };
  alma = pkgs.callPackage ./pkgs/alma { wrapBuddy = pkgs.callPackage ./pkgs/wrap-buddy { }; };
  rime-frost = pkgs.callPackage ./pkgs/rime-frost { };
  vortex = pkgs.callPackage ./pkgs/vortex { };
  pcsx2-parallel-gs = pkgs.callPackage ./pkgs/pcsx2-parallel-gs { };
  inherit pg0;
  pg0-embedded = pkgs.python3Packages.callPackage ./pkgs/pg0-embedded { inherit pg0; };
}
