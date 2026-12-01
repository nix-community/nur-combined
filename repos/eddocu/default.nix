# Eddocu's NUR repository: nur.repos.eddocu.<package>. https://github.com/nix-community/NUR
{ pkgs ? import <nixpkgs> { } }:
{
  eddocu = pkgs.callPackage ./pkgs/eddocu { };
}
