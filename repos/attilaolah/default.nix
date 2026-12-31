{
  pkgs ? import <nixpkgs> {},
}: let
  packages = import ./lib/packages.nix;
in
  (
    if pkgs == null
    then {}
    else packages.mkPackages pkgs
  )
  // {
    overlays.default = packages.overlay;
  }
