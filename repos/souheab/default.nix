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

{
  # The `lib`, `overlays`, `nixosModules`, `homeModules`,
  # `darwinModules` and `flakeModules` names are special
  lib = import ./lib { inherit pkgs; }; # functions
  nixosModules = import ./nixos-modules; # NixOS modules
  # homeModules = { }; # Home Manager modules
  # darwinModules = { }; # nix-darwin modules
  # flakeModules = { }; # flake-parts modules
  overlays = import ./overlays; # nixpkgs overlays

  anything-llm = pkgs.callPackage ./pkgs/anything-llm { };
  claude-desktop = pkgs.callPackage ./pkgs/claude-desktop { };
  garlic-transfer = pkgs.callPackage ./pkgs/garlic-transfer { };
  koharu = pkgs.callPackage ./pkgs/koharu { };
  open-pencil = pkgs.callPackage ./pkgs/open-pencil { };
  pdfcraft = pkgs.callPackage ./pkgs/pdfcraft { };
  # some-qt5-package = pkgs.libsForQt5.callPackage ./pkgs/some-qt5-package { };
  # ...
}
