{ lib, pkgs, config, ... }:

let
  cfg = config.services.uppies;
  pkgs-set = pkgs.callPackage ./../.. { };
  user = config.users.users.uppies.name;
  group = config.users.groups.uppies.name;

  inherit (lib) mkIf;
in
{
  options.services.uppies = {
    enable = lib.mkEnableOption "uppies";
    package = lib.mkPackageOption pkgs-set "uppies" { nullable = true; };

    configureNginx = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to configure nginx to serve uppies.";
    };

    domain = lib.mkOption {
      type = with lib.types; nullOr str;
      default = null;
      example = "uppies.example.com";
      description = "The domain under which uppies will be reachable.";
    };
    
    port = lib.mkOption {
      type = lib.types.nullOr lib.types.port;
      default = 8080;
    };
  };

  config = mkIf cfg.enable {

    services.nginx = mkIf cfg.configureNginx {
      enable = true;
      upstreams.uppies.servers."127.0.0.1:${toString cfg.port}" = { };
      virtualHosts.${cfg.domain} = {
        forceSSL = true;
        locations = {
          "/".proxyPass = "http://uppies";
        };
      };
    };
    
    systemd.services.uppies = {
      # description = "pVPN Daemon - Proton VPN Connection Manager";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        User = user;
        Group = group;
        ExecStart = "${lib.getExe cfg.package} -addr :${toString cfg.port}";
        Restart = "always";
        RestartSec = 15;
        WorkingDirectory = "/var/lib/uppies";
        # RuntimeDirectory = "uppies";
        StateDirectory = "uppies";
        StateDirectoryMode = "0700";
        PrivateTmp = true;
        ProcSubset = "pid";
        ProtectClock = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectProc = "noaccess";
        ProtectSystem = "strict";
        RemoveIPC = true;
        LockPersonality = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
      };
    };

    users = {
      groups.uppies = { };
      users.uppies = {
        inherit group;
        isSystemUser = true;
      };
    };
  };
}
