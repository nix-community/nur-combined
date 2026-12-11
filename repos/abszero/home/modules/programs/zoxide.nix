{ config, lib, ... }:

let
  inherit (lib) mkEnableOption mkIf;
  cfg = config.abszero.programs.zoxide;
in

{
  options.abszero.programs.zoxide.enable = mkEnableOption "zoxide";

  config = mkIf cfg.enable {
    programs = {
      zoxide.enable = true;
      nushell.shellAliases.zz = "z -";
    };

    home.shellAliases.zz = "z -";
  };
}
