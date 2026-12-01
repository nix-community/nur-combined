# akshatagarwl's NUR packages. Takes pkgs; never imports <nixpkgs> itself.
{pkgs ? import <nixpkgs> {}}: {
  lib = import ./lib {inherit pkgs;};
  nixosModules = import ./nixos-modules;
  overlays = import ./overlays;

  benchstat = pkgs.callPackage ./pkgs/benchstat {};
  cargo-dylint = pkgs.callPackage ./pkgs/cargo-dylint {};
  cargo-hawk = pkgs.callPackage ./pkgs/cargo-hawk {};
  cargo-unused-allow = pkgs.callPackage ./pkgs/cargo-unused-allow {};
  cargo-workspace-unused-pub = pkgs.callPackage ./pkgs/cargo-workspace-unused-pub {};
  pmat = pkgs.callPackage ./pkgs/pmat {};
  telemetrygen = pkgs.callPackage ./pkgs/telemetrygen {};
  warnalyzer = pkgs.callPackage ./pkgs/warnalyzer {};
}
