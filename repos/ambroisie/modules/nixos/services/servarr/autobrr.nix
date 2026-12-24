# IRC-based indexer
{ config, lib, ... }:
let
  cfg = config.my.services.servarr.autobrr;
in
{
  options.my.services.servarr.autobrr = with lib; {
    enable = mkEnableOption "autobrr IRC announce tracker" // {
      default = config.my.services.servarr.enableAll;
    };

    port = mkOption {
      type = types.port;
      default = 7474;
      example = 8080;
      description = "Internal port for webui";
    };
  };

  config = lib.mkIf cfg.enable {
    services.autobrr = {
      enable = true;

      settings = {
        inherit (cfg) port;
        checkForUpdates = false;
      };
    };

    my.services.nginx.virtualHosts = {
      autobrr = {
        inherit (cfg) port;
        websocketsLocations = [ "/api" ];
      };
    };

    services.fail2ban.jails = {
      autobrr = {
        settings = {
          port = "http,https";
        };
        filter = {
          Definition = {
            failregex = ''"message":"Auth: Failed login attempt username: \[.*\] ip: <ADDR>"'';
            journalmatch = "_SYSTEMD_UNIT=autobrr.service";
          };
        };
      };
    };
  };
}
