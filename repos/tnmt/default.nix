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
  # Only required for msgvault (bun2nix's fetchBunDeps + hook). Callers that
  # don't need msgvault can omit this.
  bun2nix ? null,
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

  oneaws = pkgs.callPackage ./pkgs/oneaws { };
  kagiana = pkgs.callPackage ./pkgs/kagiana { };
  sozoro-bridge = pkgs.callPackage ./pkgs/sozoro-bridge { };
  mdhq = pkgs.callPackage ./pkgs/mdhq { };
  # bun2nix is only available when this file is evaluated through the flake
  # (flake.nix passes bun2nix.packages.${system}.default). The legacy
  # nix-env/nix-build CI path used by build.yml has no way to supply a flake
  # input, so skip msgvault there instead of crashing the whole evaluation.
  msgvault =
    if bun2nix == null then null else pkgs.callPackage ./pkgs/msgvault { inherit bun2nix; };
  roots = pkgs.callPackage ./pkgs/roots { };
  sheprd = pkgs.callPackage ./pkgs/sheprd { };
  givy = pkgs.callPackage ./pkgs/givy { };
  op-cached = pkgs.callPackage ./pkgs/op-cached { };
  symbol-desktop-wallet = pkgs.callPackage ./pkgs/symbol-desktop-wallet { };
  proton-drive-cli = pkgs.callPackage ./pkgs/proton-drive-cli { };
  plannotator = pkgs.callPackage ./pkgs/plannotator { };
  asyar = pkgs.callPackage ./pkgs/asyar { };
  tern = pkgs.callPackage ./pkgs/tern { };
  immurok = pkgs.callPackage ./pkgs/immurok { };
  fcitx5-karukan = pkgs.callPackage ./pkgs/fcitx5-karukan { };
}
