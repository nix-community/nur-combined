{
  system ? builtins.currentSystem,
  pkgs ? import <nixpkgs> {inherit system;}
}: let
  overlay = import ./pkgs;
  mypkgs = overlay pkgs null;
in
  {
    lib = import ./lib {inherit pkgs;}; # functions
    modules = import ./modules; # NixOS modules
    pkgs = mypkgs; # custom packages.
  }
  // (overlay pkgs null)
