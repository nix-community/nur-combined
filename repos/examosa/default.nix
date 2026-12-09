{pkgs ? import <nixpkgs> {}}: let
  inherit (pkgs) lib;

  packages = lib.packagesFromDirectoryRecursive {
    inherit (pkgs) callPackage newScope;
    directory = ./packages;
  };
in
  packages
  // {
    overlays = import ./overlays;
  }
