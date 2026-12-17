{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib)
    # keep-sorted start
    filterAttrsRecursive
    getExe
    last
    mkEnableOption
    mkIf
    mkOption
    mkPackageOption
    optional
    splitString
    toInt
    types
    # keep-sorted end
    ;

  inherit (types)
    # keep-sorted start
    attrs
    bool
    enum
    ints
    listOf
    nullOr
    path
    str
    submodule
    # keep-sorted end
    ;

  cfg = config.services.rustypaste;

  configFormat = pkgs.formats.toml { };

  listenPort = toInt (last (splitString ":" cfg.settings.server.address));
in
{
  options.services.rustypaste = {
    enable = mkEnableOption "rustypaste, a minimal file upload/pastebin service";
    package = mkPackageOption pkgs "rustypaste" { };
    openFirewall = mkEnableOption "opening the firewall for rustypaste";
    configFile = mkOption {
      description = "File that contains the server config, overrides {option}`services.rustypaste.settings`!";
      type = path;
      default = configFormat.generate "rustypaste.toml" (
        filterAttrsRecursive (_: value: value != null) cfg.settings
      );
      defaultText = "<<generated TOML from services.rustypaste.settings>>";
    };
    environmentFile = mkOption {
      description = ''
        File that contains environment variables for rustypaste. This file may be used for secrets.

        ::: {.note}
        Supported variables include `AUTH_TOKEN`, `AUTH_TOKENS_FILE`, `DELETE_TOKEN`, `DELETE_TOKENS_FILE` and `RUST_LOG`.
        See the [rustypaste documentation](https://github.com/orhun/rustypaste#authentication) for details.
        :::
      '';
      type = nullOr path;
      default = null;
      example = "/run/secrets/rustypaste.env";
    };
    authTokensFile = mkOption {
      description = ''
        File that contains auth tokens, one per line, should not be world-readable!

        ::: {.note}
        When specifying `AUTH_TOKENS_FILE` in {option}`services.rustypaste.environmentFile`,
        this option does not have any effect anymore.
        :::
      '';
      type = nullOr path;
      default = null;
      example = "/run/secrets/rustypaste.auth.txt";
    };
    deleteTokensFile = mkOption {
      description = ''
        File that contains delete tokens, one per line, should not be world-readable!

        ::: {.note}
        When specifying `DELETE_TOKENS_FILE` in {option}`services.rustypaste.environmentFile`,
        this option does not have any effect anymore.
        :::
      '';
      type = nullOr path;
      default = null;
      example = "/run/secrets/rustypaste.delete.txt";
    };
    settings = mkOption {
      description = ''
        rustypaste server config

        ::: {.warning}
        These settings will be world-readable, do not use for secrets!
        Instead, specify a secret environment file in {option}`services.rustypaste.environmentFile`.
        :::
      '';
      type = submodule {
        freeformType = attrs;
        options = {
          config.refresh_rate = mkOption {
            description = "How often the config file is checked for changes";
            type = str;
            default = "1s";
            example = "5s";
          };
          server = {
            address = mkOption {
              description = ''
                Address and port to bind to.

                ::: {.note}
                At least one of {option}`services.rustypaste.settings.server.address` and
                {option}`services.rustypaste.settings.server.socket` needs to be set.
                :::
              '';
              type = nullOr str;
              default = null;
              example = "127.0.0.1:8000";
            };
            socket = mkOption {
              description = ''
                Unix domain socket to additionally bind to.

                ::: {.note}
                At least one of {option}`services.rustypaste.settings.server.address` and
                {option}`services.rustypaste.settings.server.socket` needs to be set.
                :::
              '';
              type = nullOr path;
              default = "/run/rustypaste/rustypaste.sock";
            };
            url = mkOption {
              description = "URL that can be used to access the server externally";
              type = nullOr str;
              default = null;
              example = "https://paste.example.com";
            };
            workers = mkOption {
              description = "Number of workers to start";
              type = nullOr ints.positive;
              default = null;
              example = 4;
            };
            max_content_length = mkOption {
              description = "Maximum content length of an upload";
              type = str;
              default = "10MB";
              example = "100MB";
            };
            max_upload_dir_size = mkOption {
              description = "Maximum size of the upload directory";
              type = nullOr str;
              default = null;
              example = "10GB";
            };
            upload_path = mkOption {
              description = ''
                Directory where uploaded files are stored

                ::: {.warning}
                When using anything other than the default, make sure to grant the service write access to this directory yourself.
                :::
              '';
              type = path;
              default = "/var/lib/rustypaste/upload";
              example = "/srv/rustypaste/upload";
            };
            timeout = mkOption {
              description = "Request timeout";
              type = str;
              default = "30s";
              example = "10s";
            };
            auth_tokens = mkOption {
              description = ''
                Authentication tokens required for uploading and listing files

                ::: {.warning}
                These tokens will be world-readable! Never use this in production!
                Instead, specify them in {option}`services.rustypaste.environmentFile` via `AUTH_TOKENS_FILE`,
                or using {option}`services.rustypaste.authTokensFile`.
                :::
              '';
              type = nullOr (listOf str);
              default = null;
            };
            delete_tokens = mkOption {
              description = ''
                Authentication tokens required for deleting files

                ::: {.warning}
                These tokens will be world-readable! Never use this in production!
                Instead, specify them in {option}`services.rustypaste.environmentFile` via `DELETE_TOKENS_FILE`,
                or using {option}`services.rustypaste.deleteTokensFile`.
                :::
              '';
              type = nullOr (listOf str);
              default = null;
            };
            expose_version = mkOption {
              description = "Whether to expose the version of the server";
              type = bool;
              default = false;
            };
            expose_list = mkOption {
              description = "Whether to expose a JSON formatted list of files in the upload directory";
              type = bool;
              default = false;
            };
            handle_spaces = mkOption {
              description = "How to handle spaces in filenames, either by encoding or replacing them";
              type = enum [
                "encode"
                "replace"
              ];
              default = "replace";
            };
            url_encode_filenames = mkOption {
              description = "Whether to URL encode filenames";
              type = bool;
              default = true;
            };
            hardening = mkOption {
              description = "Whether to enable security hardening headers";
              type = bool;
              default = false;
            };
          };
          landing_page = {
            text = mkOption {
              description = "Text shown on the landing page. When neither this nor {option}`services.rustypaste.settings.landing_page.file` is set, requests to the landing page are redirected to the upstream homepage";
              type = nullOr str;
              default = null;
            };
            file = mkOption {
              description = "File that contains the landing page, overrides {option}`services.rustypaste.settings.landing_page.text`";
              type = nullOr path;
              default = null;
              example = "/srv/rustypaste/index.html";
            };
            content_type = mkOption {
              description = "Content type of the landing page";
              type = str;
              default = "text/plain; charset=utf-8";
              example = "text/html; charset=utf-8";
            };
          };
          paste = {
            random_url = mkOption {
              description = "Random URL generation. Setting this to null disables random URLs, using the original filename instead";
              type = nullOr (submodule {
                freeformType = attrs;
                options = {
                  type = mkOption {
                    description = "Type of random URL to generate";
                    type = enum [
                      "alphanumeric"
                      "petname"
                    ];
                    default = "petname";
                  };
                  words = mkOption {
                    description = "Number of words for `petname` URLs";
                    type = ints.positive;
                    default = 2;
                  };
                  separator = mkOption {
                    description = "Separator between the words for `petname` URLs";
                    type = str;
                    default = "-";
                  };
                  length = mkOption {
                    description = "Length of `alphanumeric` URLs";
                    type = ints.positive;
                    default = 8;
                  };
                  suffix_mode = mkOption {
                    description = "Whether to append the random string to the original filename instead of replacing it";
                    type = bool;
                    default = false;
                  };
                  no_extension = mkOption {
                    description = "Whether to omit the file extension from `alphanumeric` URLs";
                    type = bool;
                    default = false;
                  };
                  retry_count = mkOption {
                    description = "Number of attempts to make when a generated random name collides with an existing file";
                    type = ints.positive;
                    default = 5;
                  };
                };
              });
              default = {
                type = "petname";
              };
            };
            default_extension = mkOption {
              description = "Default file extension";
              type = str;
              default = "txt";
            };
            mime_override = mkOption {
              description = "MIME type overrides by filename regex";
              type = listOf (submodule {
                options = {
                  mime = mkOption {
                    description = "MIME type to use";
                    type = str;
                    example = "image/png";
                  };
                  regex = mkOption {
                    description = "Regex that matches the filename";
                    type = str;
                    example = "^.*\\.png$";
                  };
                };
              });
              default = [ ];
              example = [
                {
                  mime = "image/png";
                  regex = "^.*\\.png$";
                }
              ];
            };
            mime_blacklist = mkOption {
              description = "MIME types that are not allowed to be uploaded";
              type = listOf str;
              default = [ ];
              example = [
                "application/x-dosexec"
                "audio/"
              ];
            };
            text_mime_overrides = mkOption {
              description = "Additional MIME types to render as text/plain when serving files";
              type = listOf str;
              default = [ ];
              example = [
                "application/toml"
                "application/yaml"
              ];
            };
            duplicate_files = mkOption {
              description = "Whether to allow duplicate uploads";
              type = bool;
              default = true;
            };
            default_expiry = mkOption {
              description = "Default expiry time of files";
              type = nullOr str;
              default = null;
              example = "1h";
            };
            delete_expired_files = {
              enabled = mkOption {
                description = "Whether to periodically delete expired files";
                type = bool;
                default = true;
              };
              interval = mkOption {
                description = "Interval between cleanups of expired files";
                type = str;
                default = "1h";
              };
            };
          };
        };
      };
      default = { };
    };
  };

  config = mkIf cfg.enable {
    warnings =
      optional (cfg.settings.server.auth_tokens != null || cfg.settings.server.delete_tokens != null)
        ''
          One or more of `services.rustypaste.settings.server.auth_tokens` and `services.rustypaste.settings.server.delete_tokens` is set.

          This copies the tokens into the world-readable Nix store.
          You should never do this in a production setup! It is recommended to use `services.rustypaste.environmentFile` instead.
        '';

    networking.firewall.allowedTCPPorts = mkIf cfg.openFirewall [ listenPort ];

    systemd.services.rustypaste = {
      description = "rustypaste, a minimal file upload/pastebin service";
      after = [ "network.target" ];
      wantedBy = [ "multi-user.target" ];
      environment = {
        AUTH_TOKENS_FILE = cfg.authTokensFile;
        DELETE_TOKENS_FILE = cfg.deleteTokensFile;
        CONFIG = cfg.configFile;
      };
      restartTriggers = [ cfg.configFile ];
      serviceConfig = {
        Type = "simple";
        ExecStart = getExe cfg.package;
        DynamicUser = true;
        EnvironmentFile = cfg.environmentFile;
        RuntimeDirectory = "rustypaste";
        StateDirectory = "rustypaste";
        WorkingDirectory = "%S/rustypaste";
        Restart = "on-failure";
        AmbientCapabilities = "";
        CapabilityBoundingSet = "";
        LockPersonality = true;
        MountAPIVFS = true;
        NoNewPrivileges = true;
        PrivateDevices = true;
        PrivateMounts = true;
        PrivateTmp = true;
        ProtectClock = true;
        ProtectControlGroups = "strict";
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectProc = "invisible";
        ProtectSystem = "strict";
        RemoveIPC = true;
        RestrictAddressFamilies = "AF_INET AF_INET6 AF_UNIX";
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        SystemCallArchitectures = "native";
        UMask = 27;
      };
    };
  };
}
