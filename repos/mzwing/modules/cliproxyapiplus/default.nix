{
  config,
  lib,
  pkgs,
  serviceLib,
  ...
}: let
  cfg = config.services.cliproxyapiplus;
  inherit (cfg) remoteSecretKeyPath;
  yamlFormat = pkgs.formats.yaml {};
  mergeConfig = (import ../../internal/config-merge {inherit pkgs;}).mkMergeConfig {
    name = "cliproxyapiplus-merge-config";
    format = "yaml";
  };

  defaultSettings = {
    port = 8317;
    remote-management.panel-github-repository = "https://github.com/kaitranntt/Cli-Proxy-API-Management-Center";
  };
  settingsFile = yamlFormat.generate "cliproxyapiplus-settings.yaml" cfg.settings;

  storeDir = builtins.storeDir or "/nix/store";
  isInStore = path: path == storeDir || lib.hasPrefix "${storeDir}/" path;

  hasConfigArgument = arg:
    arg
    == "-config"
    || arg == "--config"
    || lib.hasPrefix "-config=" arg
    || lib.hasPrefix "--config=" arg;

  # External secret files, injected at the config paths this module owns.
  secretArgs =
    lib.concatMap (path: ["--secret-lines-file" "api-keys=${path}"]) cfg.apiKeysPaths
    ++ lib.optionals (remoteSecretKeyPath != null) [
      "--secret-file"
      "remote-management.secret-key=${remoteSecretKeyPath}"
    ];

  startScript = pkgs.writeShellApplication {
    name = "cliproxyapiplus-start";
    runtimeInputs = [
      pkgs.coreutils
      mergeConfig
    ];
    text = ''
      umask 077

      data_dir=${lib.escapeShellArg cfg.dataDir}
      config_file="$data_dir/config.yaml"
      config_state="$data_dir/.cliproxyapiplus-nix-managed.json"
      config_backup="$data_dir/config.yaml.stateful"
      extra_args=(${lib.escapeShellArgs cfg.extraArgs})

      mkdir -p -- "$data_dir"
      ${lib.getExe mergeConfig} \
        "$config_file" \
        ${lib.escapeShellArg settingsFile} \
        "$config_state" \
        "$config_backup" \
        ${lib.escapeShellArgs secretArgs}

      cd -- "$data_dir"
      exec ${lib.escapeShellArg (lib.getExe cfg.package)} \
        --config "$config_file" \
        "''${extra_args[@]}"
    '';
  };

  options = {
    enable = lib.mkEnableOption "CLIProxyAPI Plus system service";

    package = lib.mkPackageOption (import ../../internal/packages.nix {inherit pkgs;}) "cliproxyapiplus" {
      pkgsText = "inputs.nur.repos.mzwing";
      extraDescription = "It is installed system-wide and used by the system service.";
    };

    dataDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/cliproxyapiplus";
      example = "/srv/cliproxyapiplus";
      description = ''
        Writable working directory containing `config.yaml`, authentication
        data, plugins, logs, and all other CLIProxyAPI Plus runtime state. It is
        also the home directory of the dedicated service account.
      '';
    };

    settings = lib.mkOption {
      inherit (yamlFormat) type;
      default = defaultSettings;
      apply = settings: lib.recursiveUpdate defaultSettings settings;
      example = lib.literalExpression ''
        {
          host = "localhost";
          port = 8317;
          auth-dir = "~/.cli-proxy-api";
          api-keys = ["replace-me"];
          routing.strategy = "round-robin";
        }
      '';
      description = ''
        Schema-agnostic YAML settings merged into the writable `config.yaml`
        before every start. The module neither enumerates nor validates
        CLIProxyAPI Plus-specific keys. Values are stored in the Nix store and
        must not contain secrets unless that exposure is acceptable. Values
        written by the management API remain intact unless their paths are
        explicitly managed here. The port defaults to 8317 and the management
        panel defaults to `kaitranntt/Cli-Proxy-API-Management-Center`.
      '';
    };

    apiKeysPaths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = ["/run/secrets/cliproxyapiplus-api-keys"];
      description = ''
        External files (outside the Nix store) containing API keys, one per
        line. Files are read at every service start, in the given order, and
        the keys are merged into the `api-keys` value of the writable
        `config.yaml`. Blank lines and lines starting with `#` are ignored;
        leading and trailing whitespace is trimmed. Duplicates are kept.
        Symbolic links are followed, so sops-nix and agenix secrets can be
        used. A missing or unreadable file aborts the service start. This
        option is mutually exclusive with `settings.api-keys`. Changes to
        these files take effect on the next service restart. The service
        account must have read permission on the files.
      '';
    };

    remoteSecretKeyPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/run/secrets/cliproxyapiplus-remote-secret-key";
      description = ''
        External file (outside the Nix store) containing the Management API
        secret key. It is read at every service start; the first non-blank,
        non-comment line, with leading and trailing whitespace trimmed,
        becomes `remote-management.secret-key` of the writable
        `config.yaml`. Symbolic links are followed, so sops-nix and agenix
        secrets can be used. A missing, unreadable, or effectively empty
        file aborts the service start. This option is mutually exclusive
        with `settings.remote-management.secret-key`. Changes to the file
        take effect on the next service restart. The service account must
        have read permission on the file.
      '';
    };

    env = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      example.EXAMPLE = "example";
      description = ''
        Environment variables passed to CLIProxyAPI Plus. Values are included
        in the generated service configuration and the Nix store, so they must
        not contain secrets unless that exposure is acceptable.
      '';
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = ["--local-model"];
      description = ''
        Additional command-line arguments for the server. The module owns the
        `--config` argument, so it cannot be supplied here. Values are stored in
        the Nix store and must not contain secrets.
      '';
    };
  };

  sharedConfig = {
    assertions = [
      {
        assertion = lib.hasPrefix "/" cfg.dataDir && !isInStore cfg.dataDir;
        message = "services.cliproxyapiplus.dataDir must be an absolute path outside the Nix store";
      }
      {
        assertion = !builtins.any hasConfigArgument cfg.extraArgs;
        message = "services.cliproxyapiplus.extraArgs cannot override --config";
      }
      {
        assertion = cfg.apiKeysPaths == [] || !(cfg.settings ? "api-keys");
        message = "services.cliproxyapiplus.apiKeysPaths and services.cliproxyapiplus.settings.api-keys are mutually exclusive";
      }
      {
        assertion = builtins.all (path: lib.hasPrefix "/" path && !isInStore path) cfg.apiKeysPaths;
        message = "services.cliproxyapiplus.apiKeysPaths entries must be absolute paths outside the Nix store";
      }
      {
        assertion =
          remoteSecretKeyPath
          == null
          || !(cfg.settings ? "remote-management" && cfg.settings."remote-management" ? "secret-key");
        message = "services.cliproxyapiplus.remoteSecretKeyPath and services.cliproxyapiplus.settings.remote-management.secret-key are mutually exclusive";
      }
      {
        assertion =
          remoteSecretKeyPath
          == null
          || (lib.hasPrefix "/" remoteSecretKeyPath && !isInStore remoteSecretKeyPath);
        message = "services.cliproxyapiplus.remoteSecretKeyPath must be an absolute path outside the Nix store";
      }
    ];
  };

  mkService = {
    account ? {},
    nixos ? {},
    darwin ? {},
  }:
    serviceLib.mkSpec {
      name = "cliproxyapiplus";
      description = "CLIProxyAPI Plus proxy service";
      packages = [cfg.package];

      process = {
        executable = lib.getExe startScript;
        environment = cfg.env;
        workingDirectory = cfg.dataDir;
        umask = "0077";
      };

      account =
        lib.recursiveUpdate {
          logicalName = "cliproxyapiplus";
          home = cfg.dataDir;
          description = "CLIProxyAPI Plus service user";
        }
        account;

      lifecycle = {
        autostart = true;
        restart = "on-failure";
        restartBackoffSeconds = 5;
        stopTimeoutSeconds = 90;
      };

      inherit nixos darwin;
    };
in {
  inherit options sharedConfig mkService;
}
