# NixOS module for the Decky Loader service.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.decky-loader;

  loaderPackage = cfg.package.overridePythonAttrs (old: {
    dependencies = old.dependencies ++ (cfg.extraPythonPackages old.passthru.python.pkgs);
  });
in
{
  options.services.decky-loader = {
    enable = lib.mkEnableOption "Decky Loader";

    package = lib.mkPackageOption pkgs "decky-loader" { };

    extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      example = lib.literalExpression "[ pkgs.procps pkgs.unzip ]";
      description = "Extra packages to add to the service PATH.";
    };

    extraPythonPackages = lib.mkOption {
      type = lib.types.functionTo (lib.types.listOf lib.types.package);
      default = _: [ ];
      defaultText = lib.literalExpression "pythonPackages: [ ]";
      description = "Extra Python packages to add to the loader environment.";
    };

    stateDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/decky-loader";
      description = "Directory for plugins, settings, themes and plugin data.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "decky";
      description = "Unprivileged user that owns the state directory and runs plugins.";
    };
  };

  config = lib.mkIf cfg.enable {
    users.users = lib.mkIf (cfg.user == "decky") {
      decky = {
        group = "decky";
        home = cfg.stateDir;
        isSystemUser = true;
      };
    };

    users.groups = lib.mkIf (cfg.user == "decky") {
      decky = { };
    };

    # The loader needs root: it drops privileges to `user` for plugins.
    systemd.services.decky-loader = {
      description = "Decky Loader";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];

      environment = {
        UNPRIVILEGED_USER = cfg.user;
        UNPRIVILEGED_PATH = cfg.stateDir;
        PLUGIN_PATH = "${cfg.stateDir}/plugins";
      };

      path = cfg.extraPackages;

      preStart = ''
        mkdir -p "${cfg.stateDir}"
        chown -R "${cfg.user}:" "${cfg.stateDir}"
      '';

      unitConfig.RequiresMountsFor = cfg.stateDir;

      serviceConfig = {
        ExecStart = "${loaderPackage}/bin/decky-loader";
        User = "root";
        KillMode = "process";
        TimeoutStopSec = 45;
      };
    };
  };
}
