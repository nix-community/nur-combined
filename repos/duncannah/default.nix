{
  pkgs ? import <nixpkgs> { },
  nixpkgs-xr ? (import ./lib/locked-inputs.nix).nixpkgs-xr,
}:

{
  lib = import ./lib { inherit pkgs; };
  nixosModules = import ./nixos-modules;
  overlays = import ./overlays;

  gomerge = pkgs.callPackage ./pkgs/gomerge { };
  paintdotnet = pkgs.callPackage ./pkgs/paintdotnet { };
  proton-wineland = pkgs.callPackage ./pkgs/proton-wineland/package.nix { };
  tide = pkgs.fishPlugins.callPackage ./pkgs/tide { };
  wivrn-nightly = import ./pkgs/wivrn-nightly { inherit pkgs nixpkgs-xr; };
}
