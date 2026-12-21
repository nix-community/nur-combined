{
  system ? builtins.currentSystem,
  nixpkgs ? <nixpkgs>,
}: let
  overlay = import ./pkgs;
  pkgs = import nixpkgs {
    inherit system;
    overlays = [overlay];
  };
in
  {
    lib = import ./lib {inherit pkgs;}; # functions
    modules = import ./modules; # NixOS modules
    inherit pkgs; # all packages
  }
  // (overlay pkgs null)
