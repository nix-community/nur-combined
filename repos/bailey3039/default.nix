# This file describes the repository contents. It returns a set of Nix
# derivations and does NOT import <nixpkgs>; pkgs is taken as an argument
# (with a <nixpkgs> default for short local commands such as
# `nix-build -A csv-cleaner-lite`).

{ pkgs ? import <nixpkgs> { } }:

{
  csv-cleaner-lite = pkgs.callPackage ./pkgs/csv-cleaner-lite { };
}
