{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    mkPackageOption
    types
    ;

  cfg = config.services.memos;

  defaultDataDir = "/var/lib/memos";
  useStateDirectory = cfg.dataDir == defaultDataDir;

  json = pkgs.formats.json { };

  # Memos reads every *.json in the configuration directory and merges them.
  # A single file is enough, but linkFarm keeps the path a directory and makes
  # it straightforward to add more generated files later.
  generatedConfigDir = pkgs.linkFarm "memos-config" [
    {
      name = "settings.json";
      path = json.generate "settings.json" cfg.settings;
    }
  ];

  configDir = if cfg.configDir != null then cfg.configDir else generatedConfigDir;

  defaultEnvironment = {
    MEMOS_ADDR = lib.mkDefault "127.0.0.1";
    MEMOS_PORT = lib.mkDefault (toString cfg.port);
    MEMOS_DATA = lib.mkDefault (toString cfg.dataDir);
    MEMOS_DRIVER = lib.mkDefault "sqlite";
    MEMOS_INSTANCE_URL = lib.mkDefault "http://localhost:${toString cfg.port}";
  };
in
{
  # This module replaces the nixpkgs services.memos module. Users must disable
  # the upstream module in their configuration:
  #
  #   disabledModules = [ "services/misc/memos.nix" ];
  options.services.memos = {
    enable = mkEnableOption "Memos note-taking";

    package = mkPackageOption pkgs "memos" { };

    user = mkOption {
      type = types.str;
      default = "memos";
      description = "User account under which Memos runs.";
    };

    group = mkOption {
      type = types.str;
      default = "memos";
      description = "Group under which Memos runs.";
    };

    dataDir = mkOption {
      type = types.path;
      default = defaultDataDir;
      example = "/srv/memos";
      description = ''
        Directory where Memos stores its data.

        With the default value, the directory is managed by
        {option}`systemd.services.memos.serviceConfig.StateDirectory`. If you
        set a custom path, you are responsible for creating the directory with
        the appropriate ownership and permissions.
      '';
    };

    port = mkOption {
      type = types.port;
      default = 5230;
      description = ''
        TCP port on which Memos listens. Ignored when
        {env}`MEMOS_UNIX_SOCK` is set through {option}`services.memos.environment`.
      '';
    };

    openFirewall = mkOption {
      type = types.bool;
      default = false;
      description = "Whether to open {option}`services.memos.port` in the firewall.";
    };

    configDir = mkOption {
      type = types.nullOr types.path;
      default = null;
      example = "/etc/memos/config";
      description = ''
        Directory containing Memos declarative configuration files.

        When set, this directory is used instead of generating one from
        {option}`services.memos.settings`. This overrides
        {option}`services.memos.settings` entirely.

        When null, a directory is generated in the Nix store from
        {option}`services.memos.settings`.

        A user-provided directory must already exist and is mounted read-only
        into the service.
      '';
    };

    settings = mkOption {
      type = json.type;
      default = { };
      description = ''
        Declarative Memos configuration. See
        <https://usememos.com/docs/configuration/declarative-configuration>.

        Memos reads and merges every `*.json` file in its configuration
        directory. This module writes the option as a single `settings.json`
        file. For a fresh instance, resources omitted here are not managed by
        configuration and remain editable in the web interface.

        The configuration directory is generated in the Nix store and is
        world-readable. Do not put secrets directly in this option. Use
        `''${file:/run/secrets/...}` or `''${env:...}` references instead, for
        example:

        ```nix
        clientSecret = "\''${file:/run/secrets/memos-oidc-client-secret}";
        ```

        When {option}`services.memos.configDir` is set, this option is ignored.
      '';
      example = lib.literalExpression ''
        {
          instanceSettings = [
            {
              name = "instance/settings/GENERAL";
              generalSetting.disallowUserRegistration = true;
            }
          ];
        }
      '';
    };

    environment = mkOption {
      type = types.attrsOf types.str;
      default = { };
      description = ''
        Environment variables passed to Memos.

        Values are written to the systemd unit in the Nix store, so do not put
        secrets here. Use {option}`services.memos.environmentFiles` for secret
        environment files.

        {env}`MEMOS_CONFIG_DIR` is managed by this module and must not be set
        here.
      '';
      example = {
        MEMOS_INSTANCE_URL = "https://memos.example.com";
      };
    };

    environmentFiles = mkOption {
      type = types.listOf types.path;
      default = [ ];
      description = ''
        Additional systemd EnvironmentFile paths, for example generated by
        sops-nix. These are read by systemd at service start and are not copied
        to the Nix store.

        Do not set {env}`MEMOS_CONFIG_DIR` in these files: it is managed by
        this module.
      '';
      example = [ "/run/secrets/memos.env" ];
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.versionAtLeast (cfg.package.version or "0") "26.10";
        message = ''
          services.memos requires Memos >= 26.10 for declarative configuration.
          Enable the ataraxiasjel-nur overlay or set services.memos.package to a
          newer package.
        '';
      }
      {
        assertion = !(cfg.environment ? MEMOS_CONFIG_DIR);
        message = ''
          MEMOS_CONFIG_DIR is managed by services.memos. Use
          services.memos.settings or services.memos.configDir instead.
        '';
      }
    ];

    warnings = lib.optional (cfg.configDir != null && cfg.settings != { }) ''
      services.memos.settings is ignored because services.memos.configDir is set.
    '';

    users.users = mkIf (cfg.user == "memos") {
      memos = {
        description = "Memos service user";
        isSystemUser = true;
        group = cfg.group;
      };
    };

    users.groups = mkIf (cfg.group == "memos") {
      memos = { };
    };

    networking.firewall.allowedTCPPorts = mkIf cfg.openFirewall [ cfg.port ];

    systemd.services.memos = {
      description = "Memos, a privacy-first, lightweight note-taking solution";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      wants = [ "network.target" ];

      environment =
        defaultEnvironment
        // cfg.environment
        // {
          MEMOS_CONFIG_DIR = toString configDir;
        };

      serviceConfig = {
        User = cfg.user;
        Group = cfg.group;
        Type = "simple";
        Restart = "on-failure";
        RestartSec = 5;
        LimitNOFILE = 65536;
        NoNewPrivileges = true;
        LockPersonality = true;
        RemoveIPC = true;
        StateDirectory = lib.mkIf useStateDirectory "memos";
        StateDirectoryMode = lib.mkIf useStateDirectory "0700";
        ReadWritePaths = lib.mkIf (!useStateDirectory) [ cfg.dataDir ];
        ReadOnlyPaths = lib.optional (cfg.configDir != null) (toString configDir);
        ProtectSystem = "strict";
        PrivateUsers = true;
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectHostname = true;
        ProtectClock = true;
        UMask = "0077";
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        ProtectProc = "invisible";
        RuntimeDirectory = "memos";
        RuntimeDirectoryMode = "0750";
        SystemCallFilter = [
          " " # This is needed to clear the SystemCallFilter existing definitions
          "~@reboot"
          "~@swap"
          "~@obsolete"
          "~@mount"
          "~@module"
          "~@debug"
          "~@cpu-emulation"
          "~@clock"
          "~@raw-io"
          "~@privileged"
          "~@resources"
        ];
        CapabilityBoundingSet = [
          " " # Reset all capabilities to an empty set
        ];
        RestrictAddressFamilies = [
          " " # This is needed to clear the RestrictAddressFamilies existing definitions
          "none" # Remove all address families
          "AF_UNIX"
          "AF_INET"
          "AF_INET6"
        ];
        DevicePolicy = "closed";
        ProtectKernelLogs = true;
        SystemCallArchitectures = "native";
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        EnvironmentFile = cfg.environmentFiles;
        ExecStart = lib.getExe cfg.package;
      };
    };
  };
}
