{
  config,
  lib,
  pkgs,
  utils,
  ...
}:

let
  cfg = config.services.github-issue-sync-bot;
  settingsFormat = pkgs.formats.json { };

  stateDir = "/var/lib/github-issue-sync-bot";
  runtimeConfig = "/run/github-issue-sync-bot/config.json";

  privateKeyPath = cfg.settings.github.privateKeyPath or null;
  hasPrivateKeyPath =
    privateKeyPath != null
    && (lib.isString privateKeyPath || lib.isPath privateKeyPath || lib.isDerivation privateKeyPath);

  renderedSettings =
    lib.filterAttrsRecursive (_: v: v != null) cfg.settings
    // lib.optionalAttrs hasPrivateKeyPath {
      github = (cfg.settings.github or { }) // {
        privateKeyPath = "/run/credentials/github-issue-sync-bot.service/github-private-key";
      };
    };

  secretsReplacement = utils.genJqSecretsReplacement {
    loadCredential = true;
  } renderedSettings runtimeConfig;
in
{
  meta.maintainers = with lib.maintainers; [ moraxyc ];

  options.services.github-issue-sync-bot = {
    enable = lib.mkEnableOption "github-issue-sync-bot, a Matrix bot that syncs chat discussions with GitHub issues";

    package = lib.mkPackageOption pkgs "github-issue-sync-bot" { };

    environmentFile = lib.mkOption {
      type = with lib.types; nullOr path;
      default = null;
      example = "/run/secrets/github-issue-sync-bot.env";
      description = ''
        Environment file read by systemd, for extra variables such as
        `HTTP_PROXY` / `HTTPS_PROXY` (`NODE_USE_ENV_PROXY=1` is enabled by
        default so Node.js `fetch` honors them).
      '';
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = settingsFormat.type;

        options = {
          matrix = lib.mkOption {
            type = lib.types.submodule {
              freeformType = settingsFormat.type;
              options = {
                dataDir = lib.mkOption {
                  type = with lib.types; nullOr str;
                  default = "${stateDir}/matrix";
                  description = ''
                    Directory storing Matrix sync tokens, session state, and
                    cross-signing crypto state. Set to `null` to disable
                    persistence (not valid in Matrix password mode).
                  '';
                };
              };
            };
            default = { };
            description = "Matrix adapter (`@lhcfl/adapter-matrix`) settings.";
          };
        };
      };
      default = { };
      example = {
        matrix = {
          homeserverUrl = "https://matrix.example.org";
          accessToken._secret = "/run/secrets/github-issue-sync-bot-matrix-token";
          autoJoin = true;
        };
        github = {
          appId = "123456";
          privateKeyPath = "/run/secrets/github-issue-sync-bot-app.pem";
        };
        llm = {
          baseUrl = "https://api.deepseek.com/v1";
          apiKey._secret = "/run/secrets/github-issue-sync-bot-llm-api-key";
          model = "deepseek-chat";
        };
      };
      description = ''
        Configuration written to `${runtimeConfig}` at service startup. See
        `config.example.json` upstream and `@lhcfl/adapter-matrix` for accepted
        keys.

        Secret string values such as `matrix.accessToken`, `matrix.password`,
        `matrix.recoveryKey`, `github.token`, and `llm.apiKey` may be set to
        `{ _secret = "/path/to/file"; }` and are loaded via systemd
        `LoadCredential` at startup without entering the Nix store.

        When `github.privateKeyPath` is set, the referenced PEM file is mounted
        into the service via systemd `LoadCredential` so root-owned secret
        files remain readable under `DynamicUser = true`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = (cfg.settings.matrix.homeserverUrl or null) != null;
        message = "services.github-issue-sync-bot.settings.matrix.homeserverUrl must be set.";
      }
    ];

    systemd.services.github-issue-sync-bot = {
      description = "GitHub Issue Sync Bot for Matrix";
      documentation = [ "https://github.com/Lhcfl/github-issue-sync-bot" ];
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];

      environment = {
        ISSUEBOT_CONFIG = runtimeConfig;
        NODE_USE_ENV_PROXY = lib.mkDefault "1";
      };

      script = ''
        ${secretsReplacement.script}
        exec ${lib.getExe cfg.package}
      '';

      serviceConfig = {
        Type = "simple";
        EnvironmentFile = lib.optional (cfg.environmentFile != null) cfg.environmentFile;
        LoadCredential =
          secretsReplacement.credentials
          ++ lib.optional hasPrivateKeyPath "github-private-key:${privateKeyPath}";

        DynamicUser = true;
        User = "github-issue-sync-bot";
        Group = "github-issue-sync-bot";

        WorkingDirectory = stateDir;
        Restart = "on-failure";
        RestartSec = "5s";

        StateDirectory = [
          "github-issue-sync-bot"
          "github-issue-sync-bot/data"
        ]
        ++ lib.optional (
          cfg.settings.matrix.dataDir == "${stateDir}/matrix"
        ) "github-issue-sync-bot/matrix";
        StateDirectoryMode = "0750";
        RuntimeDirectory = "github-issue-sync-bot";
        RuntimeDirectoryMode = "0700";

        # Hardening
        CapabilityBoundingSet = "";
        LockPersonality = true;
        MemoryDenyWriteExecute = false; # Required by V8 JIT
        NoNewPrivileges = true;
        PrivateDevices = true;
        PrivateMounts = true;
        PrivateTmp = true;
        PrivateUsers = true;
        ProtectClock = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectProc = "invisible";
        ProtectSystem = "strict";
        RemoveIPC = true;
        RestrictAddressFamilies = [
          "AF_UNIX"
          "AF_INET"
          "AF_INET6"
          "AF_NETLINK"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        SystemCallArchitectures = "native";
        UMask = "0077";
      };
    };
  };
}
