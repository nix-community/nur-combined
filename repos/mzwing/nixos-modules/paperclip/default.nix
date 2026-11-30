{
  config,
  lib,
  pkgs,
  utils,
  ...
}: let
  cfg = config.services.paperclip;
  jsonFormat = pkgs.formats.json {};
  serviceLib = import ../../internal/system-service {
    inherit lib pkgs;
    systemdUtils = utils;
  };
  mergeConfig = (import ../../internal/config-merge {inherit pkgs;}).mkMergeConfig {
    name = "paperclip-merge-config";
    format = "json";
  };
  bind =
    if builtins.elem cfg.host ["127.0.0.1" "localhost"]
    then "loopback"
    else if cfg.host == "0.0.0.0"
    then "lan"
    else "custom";
  defaults = {
    "$meta" = {
      version = 1;
      updatedAt = "1970-01-01T00:00:00.000Z";
      source = "configure";
    };
    database =
      {
        mode = "postgres";
        backup.dir = "${cfg.dataDir}/backups";
      }
      // lib.optionalAttrs cfg.database.createLocally {
        connectionString = "postgres:///paperclip";
      };
    logging = {
      mode = "file";
      logDir = "${cfg.dataDir}/logs";
    };
    server =
      {
        deploymentMode = "authenticated";
        exposure = "private";
        inherit bind;
        inherit (cfg) host port;
        serveUi = true;
      }
      // lib.optionalAttrs (bind == "custom") {
        customBindHost = cfg.host;
      };
    storage.localDisk.baseDir = "${cfg.dataDir}/storage";
    secrets.localEncrypted.keyFilePath = "${cfg.dataDir}/secrets/master.key";
    telemetry.enabled = false;
    updates.checkEnabled = false;
  };
  settingsFile = jsonFormat.generate "paperclip-settings.json" (lib.recursiveUpdate defaults cfg.settings);
  startScript = pkgs.writeShellApplication {
    name = "paperclip-start";
    runtimeInputs = [mergeConfig];
    text = ''
      paperclip-merge-config \
        ${lib.escapeShellArg "${cfg.dataDir}/config.json"} \
        ${lib.escapeShellArg settingsFile} \
        ${lib.escapeShellArg "${cfg.dataDir}/.paperclip-nix-managed.json"} \
        ${lib.escapeShellArg "${cfg.dataDir}/config.json.stateful"}

      exec ${lib.escapeShellArg (lib.getExe cfg.package)} run -c ${lib.escapeShellArg "${cfg.dataDir}/config.json"}
    '';
  };
in {
  options.services.paperclip = {
    enable = lib.mkEnableOption "Paperclip agent orchestration";

    package = lib.mkOption {
      type = lib.types.package;
      example = lib.literalExpression "inputs.llm-agents.packages.\${pkgs.stdenv.hostPlatform.system}.paperclip";
      description = "Paperclip package to run.";
    };

    dataDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/paperclip";
      description = "Directory holding Paperclip state.";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address Paperclip listens on.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 3100;
      description = "Port Paperclip listens on.";
    };

    settings = lib.mkOption {
      inherit (jsonFormat) type;
      default = {};
      description = "Settings merged into Paperclip's writable configuration.";
    };

    database.createLocally = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Create a local PostgreSQL database and user.";
    };

    environmentFiles = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [];
      description = "Environment files passed to the service.";
    };

    env = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      description = "Environment variables passed to Paperclip.";
    };

    extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [];
      description = "Additional packages available to Paperclip and its agents.";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    (serviceLib.mkNixos (serviceLib.mkSpec {
      name = "paperclip";
      description = "Paperclip agent orchestration";
      packages = [cfg.package];

      process = {
        executable = lib.getExe startScript;
        environment =
          {
            HOME = cfg.dataDir;
            PAPERCLIP_HOME = cfg.dataDir;
            PAPERCLIP_TELEMETRY_DISABLED = "1";
          }
          // lib.optionalAttrs cfg.database.createLocally {
            PGHOST = "/run/postgresql";
          }
          // cfg.env;
        workingDirectory = cfg.dataDir;
        umask = "0077";
      };

      account = {
        logicalName = "paperclip";
        home = cfg.dataDir;
        description = "Paperclip service user";
      };

      nixos = {
        requires = lib.optional cfg.database.createLocally "postgresql.service";
        after = ["network-online.target"] ++ lib.optional cfg.database.createLocally "postgresql.service";
        wants = ["network-online.target"];
        serviceConfig =
          (import ../../internal/system-service/systemd-hardening.nix)
          // {
            ReadWritePaths = [cfg.dataDir];
            EnvironmentFile = cfg.environmentFiles;
          };
        extraConfig.path = cfg.extraPackages;
      };
    }))
    {
      systemd.tmpfiles.rules = ["d ${cfg.dataDir} 0750 paperclip paperclip -"];
      services.postgresql = lib.mkIf cfg.database.createLocally {
        enable = true;
        ensureDatabases = ["paperclip"];
        ensureUsers = [
          {
            name = "paperclip";
            ensureDBOwnership = true;
          }
        ];
      };
    }
  ]);
}
