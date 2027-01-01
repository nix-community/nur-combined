{
  pkgs ? import <nixpkgs> { },
}:
let
  packages = rec {
    codex-bin = pkgs.callPackage ./pkgs/codex-bin { };
    delta-bin = pkgs.callPackage ./pkgs/delta-bin { };
    determinate-nix = pkgs.callPackage ./pkgs/determinate-nix { };
    fcitx5-vinput-lite = pkgs.callPackage ./pkgs/fcitx5-vinput-lite { };
    huacnlee-cargo-bin = pkgs.callPackage ./pkgs/huacnlee-cargo-bin { };
    kvlibadwaita-kvantum = pkgs.callPackage ./pkgs/kvlibadwaita-kvantum.nix { };
    lore = pkgs.callPackage ./pkgs/lore { };
    nix-hash = pkgs.callPackage ./pkgs/nix-hash { };
    pi-roam = pkgs.callPackage ./pkgs/pi-roam.nix { };
    symseek = pkgs.callPackage ./pkgs/symseek.nix { };
    t3code-bin = pkgs.callPackage ./pkgs/t3code-bin { channel = "stable"; };
    t3code-nightly-bin = t3code-bin.override { channel = "nightly"; };
    tauritavern = pkgs.callPackage ./pkgs/tauritavern.nix { };
    vite-plus-bin = pkgs.callPackage ./pkgs/vite-plus-bin { };
    yaasm = pkgs.callPackage ./pkgs/yaasm.nix { };
  };
in
packages
// {
  lib = import ./lib { inherit pkgs; };
  inherit (import ./modules) nixosModules homeModules;
  overlays = import ./overlays;

  # Top-level packages must evaluate without import from derivation (IFD).
  # Packages requiring IFD belong in impure.
  impure = { };

  # Keep packaging sources out of the NUR package index; build-jobs enables recursion.
  repo-sources = pkgs.lib.mapAttrs (_: package: package.packagingSource) (
    pkgs.lib.filterAttrs (_: package: package ? packagingSource) packages
  );
}
