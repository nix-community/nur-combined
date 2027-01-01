{ pkgs, inputs, ... }:
{
  imports = [
    ../../../modules/home/users/toyvo.nix
    inputs.catppuccin.homeModules.catppuccin
    inputs.nix-index-database.homeModules.nix-index
    inputs.nur.modules.homeManager.default
    inputs.nvf.homeModules.nvf
    ../../../modules/home/secretspec.nix
  ];

  nixcfg.secretspecHM = {
    enable = true;
    loginAttempts = 12;
  };
  nixpkgs = {
    overlays = [
      inputs.nur.overlays.default
      inputs.rust-overlay.overlays.default
    ];
    config = {
      allowUnfree = true;
      allowBroken = true;
    };
  };
  home = {
    username = "droid";
    homeDirectory = "/home/droid";
  };
  programs.nix-index-database.comma.enable = true;
  nixcfg = {
    shells.enable = true;
    session.enable = true;
    users.toyvo.enable = true;
  };
}
