# Jon Deates' NUR repository (https://github.com/nix-community/NUR).
# Packages are built from the `pkgs` passed in; modules default to the package from this repository.
{
  pkgs ? import <nixpkgs> { },
}:

{
  nixosModules = import ./modules/nixos.nix;
  homeModules = import ./modules/home-manager.nix;

  space-wallpaper = pkgs.callPackage ./pkgs/space-wallpaper { };
}
