{ packagesFor }:
{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.services.anemoi;
  skyenet = packagesFor pkgs;
in
{
  options.services.anemoi = {
    enable = lib.mkEnableOption "anemoi, a dynamic DNS server";
    package = lib.mkPackageOption skyenet "anemoi" { pkgsText = "skyenet"; };
    configFile = lib.mkOption {
      type = lib.types.externalPath;
      example = "/etc/anemoi/config.yml";
      description = ''
        The configuration file. It is read by the service manager, so it can be
        readable by root only. Relative paths in it are relative to
        `/var/lib/anemoi`.
      '';
    };
    verbose = lib.mkOption {
      type = lib.types.bool;
      default = false;
      example = true;
      description = "Whether to enable verbose logging.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.anemoi = {
      description = "Anemoi DDNS";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];

      serviceConfig = {
        DynamicUser = true;
        WorkingDirectory = "%S/anemoi";
        StateDirectory = "anemoi";
        LoadCredential = "config.yml:${cfg.configFile}";
        ExecStart = "${lib.getExe cfg.package}${lib.optionalString cfg.verbose " -v"} --config %d/config.yml server";
        Restart = "always";
      };
    };
  };
}
