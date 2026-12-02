# The weld packages repository, in the shape the Nix User Repository
# (NUR) expects: a function that takes pkgs and returns a set of
# derivations, one attribute per package.
#
# This file does NOT import <nixpkgs> itself. NUR passes pkgs in when
# it evaluates the repository; every dependency comes from that pkgs.
# The default value below only serves local development, so the
# repository can also be built and checked on its own:
#
#     nix-build -A weld
#     nix-shell --arg pkgs 'import <nixpkgs> {}' -A weld
#
{ pkgs ? import <nixpkgs> { } }:

{
  weld = pkgs.callPackage ./pkgs/weld { };
}
