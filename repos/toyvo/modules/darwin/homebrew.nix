{
  config,
  lib,
  ...
}:
let
  cfg = config.nixcfg.darwin.homebrew;
in
{
  options.nixcfg.darwin.homebrew.enable =
    lib.mkEnableOption "homebrew with default casks and activation settings";

  config = lib.mkIf cfg.enable {
    homebrew = {
      enable = true;
      onActivation = {
        autoUpdate = true;
        upgrade = true;
      };
      taps = [
        {
          name = "netbirdio/tap";
          trusted = true;
        }
      ];
      casks = [
        {
          name = "firefox";
        }
        {
          name = "pi-roam";
        }
        {
          name = "proton-drive";
        }
        {
          name = "protonvpn";
        }
        {
          name = "netbirdio/tap/netbird-ui";
          trusted = true;
        }
      ];
    };
  };
}
