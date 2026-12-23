{ pkgs ? import <nixpkgs> { } }:
{
  accessimind-reader-preview = pkgs.callPackage ./pkgs/accessimind-reader-preview { };
}
