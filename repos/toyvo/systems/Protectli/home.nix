{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ../../modules/home/users/toyvo.nix
    inputs.plasma-manager.homeModules.plasma-manager
    inputs.catppuccin.homeModules.catppuccin
    inputs.nix-index-database.homeModules.nix-index
    inputs.nur.modules.homeManager.default
    inputs.nvf.homeModules.nvf
    ../../modules/home/secretspec.nix
  ];
  # knot.toyvo.dev: off-LAN fallback to the nas's NetBird IP (with
  # HostKeyAlias) is defined in modules/home/users/toyvo.nix — the
  # LAN router-relay probe fails here and the fallback takes over.
  nixpkgs = {
    overlays = [
      inputs.nixpkgs-esp-dev.overlays.default
      inputs.nur.overlays.default
      inputs.rust-overlay.overlays.default
    ];
    config = {
      allowUnfree = true;
      allowBroken = true;
    };
  };

  # Headless tmpfs host: fs key provider; login retried (boot-time
  # activation races DNS, which once left secretspec-keys empty).
  nixcfg.secretspecHM = {
    enable = true;
    useFsKeyProvider = true;
    loginAttempts = 12;
  };
}
