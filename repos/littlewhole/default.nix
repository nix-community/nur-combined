{ pkgs ? import <nixpkgs> { } }:
{
  pairview = pkgs.callPackage ./package.nix { };
}
