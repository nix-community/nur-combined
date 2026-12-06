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
  system = "aarch64-linux";
  unstablePkgs = import inputs.nixos-unstable {
    inherit system;
    config.allowUnfree = true;
  };
in
inputs.home-manager.lib.homeManagerConfiguration {
  extraSpecialArgs = {
    inherit
      ekaPkgs
      homelab
      inputs
      stablePkgs
      system
      unstablePkgs
      ;
  };
  modules = [ ./home.nix ];
  pkgs = unstablePkgs;
}
