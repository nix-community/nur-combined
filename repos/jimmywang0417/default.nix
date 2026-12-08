{ pkgs }:
import ./pkgs { inherit pkgs; }
// {
  nixosModules = import ./nixos-modules;
  overlays.default = import ./overlay.nix;
}
