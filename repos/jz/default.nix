{
  pkgs ? import <nixpkgs> { },
}:

{
  nixosModules = import ./nixos-modules;
  overlays = import ./overlays;

  azzurro = pkgs.callPackage ./pkgs/azzurro { };
  brb = pkgs.callPackage ./pkgs/brb { };
  dcr-wim = pkgs.callPackage ./pkgs/dcr-wim { };
  gflex = pkgs.callPackage ./pkgs/gflex { };
  patina = pkgs.callPackage ./pkgs/patina { };
  rpgp = pkgs.callPackage ./pkgs/rpgp { };
}
