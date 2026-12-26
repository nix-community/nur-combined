{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.deemix-webui;

  defaultUser = "deemix";
  defaultGroup = "deemix";
in
{
  options.services.deemix-webui = {
    enable = lib.mkEnableOption "deemix, a Deezer downloader with a web interface";

    package = lib.mkOption {
      type = lib.types.package;
      default =
        pkgs.deemix or (pkgs.callPackage ../pkgs/deemix {
          maintainers = import ../lib/maintainers.nix;
        });
      defaultText = lib.literalExpression "pkgs.deemix";
      description = "The deemix package to use.";
    };

    musicPath = lib.mkOption {
      type = lib.types.str;
      description = ''
        Directory into which deemix will download music. It must be writable
        by the service user.
      '';
    };

    port = lib.mkOption {
      type = lib.types.port;
      description = "Port on which the web interface is served.";
      default = 6595;
    };

    address = lib.mkOption {
      type = lib.types.str;
      description = "Address on which the web interface is served.";
      default = "0.0.0.0";
    };

    allowedHosts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      description = ''
        Hostnames accepted as reverse-proxy hosts. Requests carrying another
        Host header are rejected; see `DEEMIX_ALLOWED_HOSTS` upstream.
      '';
      default = [ ];
      example = [ "music.example.com" ];
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      description = "Whether to open the web interface port in the firewall.";
      default = false;
    };

    singleUser = lib.mkOption {
      type = lib.types.bool;
      description = "Enable single-user mode (no login screen).";
      default = true;
    };

    user = lib.mkOption {
      type = lib.types.str;
      description = "User under which deemix runs.";
      default = defaultUser;
    };

    group = lib.mkOption {
      type = lib.types.str;
      description = "Group under which deemix runs.";
      default = defaultGroup;
    };
  };

  config = lib.mkIf cfg.enable {
    users.users = lib.mkIf (cfg.user == defaultUser) {
      ${defaultUser} = {
        isSystemUser = true;
        group = cfg.group;
      };
    };

    users.groups = lib.mkIf (cfg.group == defaultGroup) {
      ${defaultGroup} = { };
    };

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];

    systemd.services.deemix-webui = {
      description = "deemix web interface";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];

      environment = {
        DEEMIX_DATA_DIR = "/var/lib/deemix-webui";
        DEEMIX_MUSIC_DIR = cfg.musicPath;
        DEEMIX_SERVER_PORT = toString cfg.port;
        DEEMIX_HOST = cfg.address;
        DEEMIX_SINGLE_USER = lib.boolToString cfg.singleUser;
        DEEMIX_ALLOWED_HOSTS = lib.concatStringsSep "," cfg.allowedHosts;
      };

      serviceConfig = {
        ExecStart = lib.getExe' cfg.package "deemix-webui";
        StateDirectory = "deemix-webui";
        User = cfg.user;
        Group = cfg.group;
        Restart = "on-failure";
        RestartSec = "10s";
      };
    };
  };
}
