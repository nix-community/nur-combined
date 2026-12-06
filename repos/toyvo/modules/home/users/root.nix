{
  config,
  lib,
  pkgs,
  system,
  inputs,
  ...
}:
let
  cfg = config.nixcfg;
in
{
  imports = [
    ../catppuccin.nix
    ../shells.nix
    ../session.nix
    ../sops.nix
    ../programs/editors/helix.nix
  ];
  options.nixcfg.users.root.enable = lib.mkEnableOption "Enable root profile";

  config = lib.mkIf cfg.users.root.enable {
    home = {
      packages = [
        (pkgs.callPackage ../../../pkgs/toyvo-neovim { })
      ];
      sessionVariables.EDITOR = "nvim";
    };
    programs = {
      man.package = pkgs.man;
      helix.enable = true;
    };
  };
}
