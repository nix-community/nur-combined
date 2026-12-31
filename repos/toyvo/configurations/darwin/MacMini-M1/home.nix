{ inputs, ... }:
{
  imports = [
    ../../../modules/home/users/toyvo.nix
    inputs.mac-app-util.homeManagerModules.default
    inputs.catppuccin.homeModules.catppuccin
    inputs.nix-index-database.homeModules.nix-index
    inputs.nur.modules.homeManager.default
    inputs.nvf.homeModules.nvf
    ../../../modules/home/secretspec.nix
  ];

  nixcfg.secretspecHM.enable = true;
  nixpkgs = {
    overlays = [
      inputs.nixpkgs-esp-dev.overlays.default
      inputs.nur.overlays.default
      inputs.rust-overlay.overlays.default
      (import ../../../overlays/darwin-clang23-fixes.nix)
    ];
    config = {
      allowUnfree = true;
      allowBroken = true;
    };
  };
}
