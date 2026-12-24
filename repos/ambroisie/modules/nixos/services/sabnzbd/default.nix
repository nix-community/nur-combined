# Usenet binary client.
{ config, lib, ... }:
let
  cfg = config.my.services.sabnzbd;
in
{
  options.my.services.sabnzbd = with lib; {
    enable = mkEnableOption "SABnzbd binary news reader";

    port = mkOption {
      type = types.port;
      default = 9090;
      example = 4242;
      description = "The port on which SABnzbd will listen for incoming HTTP traffic";
    };
  };

  config = lib.mkIf cfg.enable {
    services.sabnzbd = {
      enable = true;
      group = "media";

      # Don't warn about the config file
      configFile = null;
      # I want to configure servers outside of Nix
      allowConfigWrite = true;

      settings = {
        misc = {
          host = "127.0.0.1";
          inherit (cfg) port;
        };
      };
    };

    # Set-up media group
    users.groups.media = { };

    my.services.nginx.virtualHosts = {
      sabnzbd = {
        inherit (cfg) port;
      };
    };

    services.fail2ban.jails = {
      sabnzbd = {
        settings = {
          port = "http,https";
          # Unfortunately, sabnzbd does not log to systemd journal
          backend = "auto";
          # FIXME: path to log file
          logpath = "/var/lib/sabnzbd/logs/sabnzbd.log";
        };
        filter = {
          Definition = {
            failregex = [
              ''^.*WARNING.*API Key incorrect, Use the api key from Config->General in your 3rd party program: .* \(X-Forwarded-For: <ADDR>\) .*$''
              ''^.*WARNING.*API Key incorrect, Use the api key from Config->General in your 3rd party program: <ADDR> .*$''
              ''^.*WARNING.*API Key missing, please enter the api key from Config->General into your 3rd party program: .* \(X-Forwarded-For: <ADDR>\) .*$''
              ''^.*WARNING.*API Key missing, please enter the api key from Config->General into your 3rd party program: <ADDR> .*$''
              ''^.*WARNING.*Refused connection from: .* \(X-Forwarded-For: <ADDR>\) .*$''
              ''^.*WARNING.*Refused connection from: <ADDR> .*$''
              ''^.*WARNING.*Refused connection with hostname ".*" from: .* \(X-Forwarded-For: <ADDR>\) .*$''
              ''^.*WARNING.*Refused connection with hostname ".*" from: <ADDR> .*$''
              ''^.*WARNING.*Unsuccessful login attempt from .* \(X-Forwarded-For: <ADDR>\) .*$''
              ''^.*WARNING.*Unsuccessful login attempt from <ADDR> .*$''
            ];
            journalmatch = "_SYSTEMD_UNIT=sabnzbd.service";
          };
        };
      };
    };
  };
}
