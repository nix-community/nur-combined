# NUR entry point. NUR evaluates this file with its own pkgs and expects
# a set of derivations back. It must not import <nixpkgs> itself; the
# default below only applies to local use such as:
#     nix-build -A iis-honeypot
# Package expression lives in packaging/nur/, next to the other distro
# packaging. The flake in flake.nix remains the primary Nix interface.

{ pkgs ? import <nixpkgs> { } }:

{
  iis-honeypot = pkgs.callPackage ./packaging/nur/iis-honeypot.nix { };
}
