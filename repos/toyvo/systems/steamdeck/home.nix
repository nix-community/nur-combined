{ inputs, ... }:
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

  # Headless (no gnome-keyring): fs key provider; login retried because
  # boot-time HM activation races DNS readiness (Protectli lesson).
  nixcfg.secretspecHM = {
    enable = true;
    useFsKeyProvider = true;
    loginAttempts = 12;
  };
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
}
