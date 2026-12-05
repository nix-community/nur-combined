{
  self,
  inputs,
  ...
}:
{
  imports = [
    inputs.flake-parts.flakeModules.easyOverlay
  ];
  perSystem =
    {
      pkgs,
      config,
      ...
    }:
    let
      packageSet = import ./. { inherit pkgs; };
    in
    {
      overlayAttrs = removeAttrs packageSet [
        "callPackage"
        "newScope"
        "overrideScope"
        "packages"
        "nixosModules"
      ];
      # `stdenvAdapters` is not a package: expose it through the overlay only.
      packages = removeAttrs config.overlayAttrs [
        "stdenvAdapters"
      ];
    };

  flake = {
    # Overlay only, for consumers that compose it themselves.
    nixosModules.overlay = {
      nixpkgs.overlays = [ self.overlays.default ];
    };

    # Backwards-compatible default: the service modules plus the overlay.
    # Consumers that already apply `overlays.default` to their own `pkgs`
    # should import `nixosModules.modules` instead: adding `nixpkgs.overlays`
    # to an already constructed `pkgs` makes the nixpkgs module re-import
    # nixpkgs in full
    # (`cfg.pkgs.appendOverlays cfg.overlays` in nixos/modules/misc/nixpkgs.nix).
    nixosModules.default = {
      imports = with self.nixosModules; [
        modules
        overlay
      ];
    };
  };
}
