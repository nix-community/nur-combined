# The packages of this repository, as a set, for NUR and for nix-build -A carbium.
{
  pkgs ? import <nixpkgs> { },
}:

{
  carbium = pkgs.callPackage ./pkgs/carbium { };
}
