{
  pkgs ? import <nixpkgs> { },
  ...
}:
let
  dirs = pkgs.lib.filterAttrs (
    name: type: type == "directory" && builtins.pathExists (./pkgs + "/${name}/default.nix")
  ) (builtins.readDir ./pkgs);
  packages = builtins.mapAttrs (name: _: callPackage (./pkgs + "/${name}") { }) dirs;
  # Prefer sibling packages over identically named packages in nixpkgs.
  callPackage = pkgs.newScope packages;
in
packages
// rec {
  lib = import ./lib { inherit pkgs; };
  nixosModules = import ./nixosModules;
  overlays = import ./overlays;
  homeModules = import ./homeModules;

  # Keep existing NUR imports working.
  modules = nixosModules;
  hmModules = homeModules;
}
