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
    ../../modules/home/users/chloe.nix
    ../../modules/home/users/root.nix
    ../../modules/home/users/agent.nix
    inputs.plasma-manager.homeModules.plasma-manager
    inputs.catppuccin.homeModules.catppuccin
    inputs.nix-index-database.homeModules.nix-index
    inputs.nur.modules.homeManager.default
    inputs.nvf.homeModules.nvf
    ../../modules/home/secretspec.nix
  ];
  nixpkgs = {
    overlays = [
      inputs.nixpkgs-esp-dev.overlays.default
      inputs.nur.overlays.default
      inputs.rust-overlay.overlays.default
      (import ../../overlays/python-metadata-check-fix.nix)
    ];
    config = {
      allowUnfree = true;
      allowBroken = true;
    };
  };

  # This file is sharedModules for every HM user on nas (toyvo, chloe,
  # root, agent) — only enable for toyvo, or all four users would run
  # the toyvo-manifest refresh and fail activation.
  nixcfg.secretspecHM = {
    enable = true;
    onlyForUsername = "toyvo";
  };
}
