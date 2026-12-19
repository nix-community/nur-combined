{ pkgs ? import <nixpkgs> { } }:

{
  lib = import ./lib { inherit pkgs; };
  modules = import ./modules;
  overlays = import ./overlays;

  paymos-cli = pkgs.callPackage ./pkgs/paymos-cli { };
  paymos-cpp-sdk = pkgs.callPackage ./pkgs/paymos-cpp-sdk { };
}
