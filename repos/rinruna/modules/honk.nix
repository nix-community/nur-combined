# NixOS module for the honk transparent proxy engine.
{ config, lib, pkgs, ... }:

let
  cfg = config.services.honkCore;
in
{
  # nixpkgs reserves the removed `services.honk` name.
  options.services.honkCore = {
    enable = lib.mkEnableOption "honk transparent proxy engine";

    package = lib.mkPackageOption pkgs "honk-core" { };

    configFile = lib.mkOption {
      type = lib.types.str;
      default = "/etc/honk/config.dae";
      description = "Path to the honk configuration file.";
    };

    assets = lib.mkOption {
      type = with lib.types; listOf path;
      default = with pkgs; [
        v2ray-geoip
        v2ray-domain-list-community
      ];
      defaultText = lib.literalExpression "with pkgs; [ v2ray-geoip v2ray-domain-list-community ]";
      description = "Assets required to run honk.";
    };

    assetsPath = lib.mkOption {
      type = lib.types.str;
      default = "${pkgs.symlinkJoin {
        name = "honk-assets";
        paths = cfg.assets;
      }}/share/v2ray";
      defaultText = lib.literalExpression ''
        (pkgs.symlinkJoin {
          name = "honk-assets";
          paths = config.services.honkCore.assets;
        })/share/v2ray
      '';
      description = "Path containing geolocation databases; overrides assets.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    systemd.services.honk-core = {
      description = "honk transparent proxy engine";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      # User sessions start after home-manager activation.
      after = [
        "network-online.target"
        "systemd-sysctl.service"
        "systemd-user-sessions.service"
      ];
      conflicts = [ "dae.service" ];

      unitConfig = {
        RequiresMountsFor = builtins.dirOf cfg.configFile;
        StartLimitIntervalSec = 300;
        StartLimitBurst = 5;
      };

      environment.DAE_LOCATION_ASSET = cfg.assetsPath;

      serviceConfig = {
        Type = "notify";
        User = "root";
        StateDirectory = "honk";
        StateDirectoryMode = "0700";
        WorkingDirectory = "/var/lib/honk";
        ExecStart = "${lib.getExe cfg.package} --disable-timestamp -c ${cfg.configFile}";
        ExecReload = "${lib.getExe cfg.package} reload";
        Restart = "on-abnormal";
        RestartSec = "5s";
        TimeoutStartSec = 120;
        TimeoutStopSec = 30;
        LimitNPROC = 4096;
        LimitNOFILE = 1048576;
        LimitMEMLOCK = "infinity";
        OOMScoreAdjust = -100;
        UMask = "0077";
      };
    };
  };
}
