let
  inputs = (import ../../.tack) { };
  ekaPkgs = import inputs.ekapkgs {
    inherit system;
    config.allowUnfree = true;
  };
  homelab = import ../../homelab.nix;
  stablePkgs = import inputs.nixos-stable {
    inherit system;
    config.allowUnfree = true;
  };
  system = "x86_64-linux";
  unstablePkgs = import inputs.nixos-unstable {
    inherit system;
    config.allowUnfree = true;
    overlays = [ (import ../../overlays/python-metadata-check-fix.nix) ];
  };
in
inputs.nixos-unstable.lib.nixosSystem {
  inherit system;
  modules = [ ./configuration.nix ];
  pkgs = unstablePkgs;
  specialArgs = {
    inherit
      ekaPkgs
      homelab
      inputs
      stablePkgs
      system
      unstablePkgs
      ;
  };
}
