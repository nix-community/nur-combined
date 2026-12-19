# Packages and NUR metadata exported by this repository.
{ pkgs ? import <nixpkgs> { config.allowUnfree = true; } }:

let
  overlay = import ./overlay.nix;
  modules = {
    imports = [ ./modules/honk.nix ];
  };
  overlayModule = {
    nixpkgs.overlays = [ overlay ];
  };
in
(import ./pkgs { inherit pkgs; }) // {
  nixosModules = {
    inherit modules;

    overlay = overlayModule;

    default = {
      imports = [
        modules
        overlayModule
      ];
    };

    # Compatibility alias for `default`.
    honk = {
      imports = [
        modules
        overlayModule
      ];
    };
  };

  overlays.default = overlay;
}
