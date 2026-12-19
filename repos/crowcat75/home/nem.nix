{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.nem;
in
{
  options.programs.nem = {
    enable = lib.mkEnableOption "the Nix Evaluation Monitor";

    package = lib.mkOption {
      type = lib.types.package;
      default = (import ../. { inherit pkgs; }).nem;
      defaultText = lib.literalExpression "(import ../. { inherit pkgs; }).nem";
      description = "NEM package to install.";
    };

    progress = lib.mkOption {
      type = lib.types.enum [
        "indeterminate"
        "dynamic"
      ];
      default = "indeterminate";
      description = "Select the activity indicator or enable function call tracing for the Call Exit Ratio.";
    };

    ui = lib.mkOption {
      type = lib.types.enum [
        "cli"
        "tui"
        "auto"
        "plain"
      ];
      default = "cli";
      description = "Select the scrollback monitor (cli), the interactive full-screen monitor (tui), or native Nix output (plain). The legacy value auto selects tui.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];
    home.sessionVariables = {
      NEM_UI = cfg.ui;
      NEM_PROGRESS = cfg.progress;
    };
  };
}
