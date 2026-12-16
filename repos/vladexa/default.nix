# This file describes your repository contents.
# It should return a set of nix derivations
# and optionally the special attributes `lib`, `overlays`,
# `nixosModules`, `homeModules`, `darwinModules` and `flakeModules`.
# It should NOT import <nixpkgs>. Instead, you should take pkgs as an argument.
# Having pkgs default to <nixpkgs> is fine though, and it lets you use short
# commands such as:
#     nix-build -A mypackage

{
  crossSystem ? null,
  pkgs ? import <nixpkgs> { inherit crossSystem; },
}:

{
  # The `lib`, `overlays`, `nixosModules`, `homeModules`,
  # `darwinModules` and `flakeModules` names are special
  lib = import ./lib { inherit pkgs; }; # functions
  nixosModules = import ./nixos-modules; # NixOS modules
  # homeModules = { }; # Home Manager modules
  # darwinModules = { }; # nix-darwin modules
  # flakeModules = { }; # flake-parts modules
  overlays = import ./overlays; # nixpkgs overlays

  mozlz4 = pkgs.callPackage ./pkgs/mozlz4 { };
  avm = pkgs.callPackage ./pkgs/avm/package.nix {
    stdenv = pkgs.gcc14Stdenv;
  };
  SteamTokenDumper = pkgs.callPackage ./pkgs/SteamTokenDumper/package.nix { };
  h3get = pkgs.callPackage ./pkgs/h3get/package.nix { };
  mapillary-tools = pkgs.callPackage ./pkgs/mapillary-tools/package.nix { };
  bgutil-ytdlp-pot-provider = import ./pkgs/bgutil-ytdlp-pot-provider { inherit pkgs; };
  proton-cachyos = pkgs.callPackage ./pkgs/proton-cachyos/package.nix { };
  proton-cachyos-v3 = pkgs.callPackage ./pkgs/proton-cachyos/package.nix {
    archVersion = "x86_64_v3";
  };
  proton-cachyos-arm64 = pkgs.callPackage ./pkgs/proton-cachyos/package.nix {
    archVersion = "arm64";
  };
  proton-cachyos-llvm = pkgs.callPackage ./pkgs/proton-cachyos/package.nix { withLLVM = true; };
  proton-cachyos-v3-llvm = pkgs.callPackage ./pkgs/proton-cachyos/package.nix {
    archVersion = "x86_64_v3";
    withLLVM = true;
  };
  # some-qt5-package = pkgs.libsForQt5.callPackage ./pkgs/some-qt5-package { };
  # ...
}
