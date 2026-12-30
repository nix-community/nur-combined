let
  inputs = (import ../../../.tack) { };
  ekaPkgs = import inputs.ekapkgs {
    inherit system;
    config.allowUnfree = true;
  };
  homelab = import ../../../homelab.nix;
  stablePkgs = import inputs.nixos-stable {
    inherit system;
    config.allowUnfree = true;
  };
  system = "aarch64-darwin";
  unstablePkgs = import inputs.nixos-unstable {
    inherit system;
    config.allowUnfree = true;
    overlays = [ (import ../../../overlays/darwin-clang23-fixes.nix) ];
  };
in
inputs.nix-darwin.lib.darwinSystem {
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
