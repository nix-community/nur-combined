{ lib, pkgs, config, ... }:

let
  inherit (lib)
    literalExpression
    mkEnableOption
    mkIf
    mkOption
    mkRemovedOptionModule
    mkRenamedOptionModule
    types
    ;

  cfg = config.services.phantom;

  settingsFormat = pkgs.formats.yaml { };

  # Phantom reads `server.port` as a string.
  finalSettings = lib.recursiveUpdate cfg.settings {
    server.port = toString cfg.settings.server.port;
  };

  configFile =
    if cfg.configFile != null then cfg.configFile
    else settingsFormat.generate "phantom-config.yml" finalSettings;

  # Phantom loads `configs/config.yml` relative to its working directory.
  workingDirectory = pkgs.runCommandLocal "phantom-workdir" { } ''
    mkdir -p $out/configs
    ln -s ${configFile} $out/configs/config.yml
  '';

  # Address nginx uses to reach phantom.
  proxyHost =
    let h = cfg.settings.server.host; in
    if h == "0.0.0.0" || h == "" then "127.0.0.1"
    else if h == "::" then "[::1]"
    else if lib.hasInfix ":" h then "[${h}]"
    else h;

  frontendType = types.submodule {
    options = {
      name = mkOption {
        type = types.str;
        example = "youtube->invidious";
        description = "Descriptive name of the redirect, shown in the preferences page.";
      };
      regex = mkOption {
        type = types.str;
        example = ''(www\.)?(youtube\.com|youtu\.be)'';
        description = "Regular expression matching the host of links to rewrite.";
      };
      alternative = mkOption {
        type = types.str;
        example = "inv.nadeko.net";
        description = "Host of the alternative frontend that matching links are rewritten to.";
      };
    };
  };

  phantomPath = [ "services" "phantom" ];
in
{
  imports = [
    (mkRenamedOptionModule (phantomPath ++ [ "host" ]) (phantomPath ++ [ "settings" "server" "host" ]))
    (mkRenamedOptionModule (phantomPath ++ [ "port" ]) (phantomPath ++ [ "settings" "server" "port" ]))
    (mkRenamedOptionModule (phantomPath ++ [ "instanceName" ]) (phantomPath ++ [ "settings" "instance" "name" ]))
    (mkRenamedOptionModule (phantomPath ++ [ "theme" ]) (phantomPath ++ [ "settings" "instance" "theme" ]))
    (mkRenamedOptionModule (phantomPath ++ [ "jsEnabled" ]) (phantomPath ++ [ "settings" "instance" "js" "enabled" ]))
    (mkRenamedOptionModule (phantomPath ++ [ "cache" "enable" ]) (phantomPath ++ [ "settings" "cache" "enabled" ]))
    (mkRenamedOptionModule (phantomPath ++ [ "cache" "duration" ]) (phantomPath ++ [ "settings" "cache" "duration" ]))
    (mkRenamedOptionModule (phantomPath ++ [ "logLevel" ]) (phantomPath ++ [ "settings" "log" "level" ]))
    (mkRenamedOptionModule (phantomPath ++ [ "extraEnvironment" ]) (phantomPath ++ [ "environment" ]))
    (mkRemovedOptionModule (phantomPath ++ [ "dataDir" ])
      "Phantom keeps no state on disk, so it no longer has a data directory.")
    (mkRemovedOptionModule (phantomPath ++ [ "extraArgs" ])
      "Phantom takes no command-line arguments; use services.phantom.settings or services.phantom.environment.")
  ];

  options.services.phantom = {
    enable = mkEnableOption "Phantom, an alternative frontend for fandom.com";

    package = mkOption {
      type = types.package;
      default = pkgs.phantom or (pkgs.callPackage ../../../pkgs/phantom { });
      defaultText = literalExpression "pkgs.phantom";
      description = "The Phantom package to run.";
    };

    user = mkOption {
      type = types.str;
      default = "phantom";
      description = ''
        User account under which Phantom runs. If left at the default, the
        user is created automatically.
      '';
    };

    group = mkOption {
      type = types.str;
      default = "phantom";
      description = ''
        Group under which Phantom runs. If left at the default, the group is
        created automatically.
      '';
    };

    settings = mkOption {
      default = { };
      description = ''
        Phantom configuration, written to `configs/config.yml`. See
        <https://codeberg.org/phantom-org/phantom/src/branch/main/configs/config.example.yml>
        for all options. Unknown keys are passed through unchanged.

        Ignored if {option}`services.phantom.configFile` is set.
      '';
      example = literalExpression ''
        {
          server.port = 10000;
          instance = {
            name = "wiki.example.org";
            theme = "light";
            frontends = [
              {
                name = "youtube->invidious";
                regex = "(www\\.)?(youtube\\.com|youtu\\.be)";
                alternative = "invidious.example.org";
              }
            ];
          };
          cache = {
            enabled = true;
            duration = 3600;
          };
        }
      '';
      type = types.submodule {
        freeformType = settingsFormat.type;

        options = {
          server = {
            host = mkOption {
              type = types.str;
              default = "0.0.0.0";
              example = "127.0.0.1";
              description = "Address to listen on.";
            };

            port = mkOption {
              type = types.port;
              default = 8080;
              example = 10000;
              description = "Port to listen on.";
            };
          };

          instance = {
            name = mkOption {
              type = types.str;
              default = if cfg.domain != null then cfg.domain else "phantom";
              defaultText = literalExpression ''
                if config.services.phantom.domain != null
                then config.services.phantom.domain
                else "phantom"
              '';
              example = "wiki.example.org";
              description = "Name of the instance, reported by `/api/instance`.";
            };

            theme = mkOption {
              type = types.enum [ "dark" "light" ];
              default = "dark";
              description = "Default theme for visitors without a saved preference.";
            };

            js.enabled = mkOption {
              type = types.bool;
              default = true;
              description = "Whether to serve the optional JavaScript enhancements.";
            };

            frontends = mkOption {
              type = types.listOf frontendType;
              default = [
                {
                  name = "youtube->invidious";
                  regex = ''(www\.)?(youtube\.com|youtu\.be)'';
                  alternative = "inv.nadeko.net";
                }
                {
                  name = "reddit->redlib";
                  regex = ''(www\.|old\.)?reddit\.com'';
                  alternative = "rd.kuuro.net";
                }
                {
                  name = "twitter->nitter";
                  regex = ''(www\.)?(twitter|x)\.com'';
                  alternative = "nt.kuuro.net";
                }
              ];
              description = ''
                Rewrites for external links found on wiki pages, pointing them
                to privacy-friendly alternative frontends. Set to `[ ]` to
                leave external links unchanged.
              '';
            };
          };

          cache = {
            enabled = mkOption {
              type = types.bool;
              default = false;
              description = "Whether to cache fetched pages in memory.";
            };

            duration = mkOption {
              type = types.ints.positive;
              default = 86400;
              example = 3600;
              description = "How long cached pages are kept, in seconds.";
            };
          };

          log.level = mkOption {
            type = types.enum [ "trace" "debug" "info" "warn" "error" "fatal" "panic" "disabled" ];
            default = "info";
            description = "Log verbosity.";
          };
        };
      };
    };

    configFile = mkOption {
      type = types.nullOr types.path;
      default = null;
      example = "/run/secrets/phantom.yml";
      description = ''
        Path to a complete Phantom `config.yml`. When set,
        {option}`services.phantom.settings` is ignored. Environment variables
        from {option}`services.phantom.environment` and
        {option}`services.phantom.environmentFiles` still take precedence.
      '';
    };

    environment = mkOption {
      type = types.attrsOf types.str;
      default = { };
      example = { INSTANCE_NAME = "wiki.example.org"; };
      description = ''
        Extra environment variables for Phantom. These override values from
        the configuration file (e.g. `SERVER_PORT`, `INSTANCE_NAME`,
        `INSTANCE_THEME`, `INSTANCE_JS_ENABLED`, `CACHE_ENABLED`,
        `CACHE_DURATION`, `LOG_LEVEL`).
      '';
    };

    environmentFiles = mkOption {
      type = types.listOf types.path;
      default = [ ];
      description = ''
        Files with environment variables to load, in the format of systemd's
        `EnvironmentFile=`. Kept out of the Nix store.
      '';
    };

    openFirewall = mkOption {
      type = types.bool;
      default = false;
      description = "Whether to open {option}`services.phantom.settings.server.port` in the firewall.";
    };

    domain = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "wiki.example.org";
      description = ''
        Public domain of this instance. Used as the default instance name and
        as the nginx virtual host when {option}`services.phantom.nginx.enable`
        is set.
      '';
    };

    nginx.enable = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Whether to set up an nginx virtual host for
        {option}`services.phantom.domain` that proxies to Phantom. Further
        settings such as TLS can be added through
        `services.nginx.virtualHosts.<domain>`.
      '';
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.nginx.enable -> cfg.domain != null;
        message = "services.phantom.nginx.enable requires services.phantom.domain to be set.";
      }
    ];

    users.users = mkIf (cfg.user == "phantom") {
      phantom = {
        isSystemUser = true;
        group = cfg.group;
        description = "Phantom service user";
      };
    };

    users.groups = mkIf (cfg.group == "phantom") {
      phantom = { };
    };

    systemd.services.phantom = {
      description = "Phantom, an alternative frontend for fandom.com";
      documentation = [ "https://codeberg.org/phantom-org/phantom" ];
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];

      inherit (cfg) environment;

      serviceConfig = {
        Type = "simple";
        ExecStart = lib.getExe cfg.package;
        WorkingDirectory = workingDirectory;
        EnvironmentFile = cfg.environmentFiles;
        User = cfg.user;
        Group = cfg.group;

        Restart = "on-failure";
        RestartSec = 5;

        # Allow binding to privileged ports, nothing else.
        AmbientCapabilities = lib.optional (cfg.settings.server.port < 1024) "CAP_NET_BIND_SERVICE";
        CapabilityBoundingSet = lib.optional (cfg.settings.server.port < 1024) "CAP_NET_BIND_SERVICE";

        # Hardening
        DevicePolicy = "closed";
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
        NoNewPrivileges = true;
        PrivateDevices = true;
        PrivateMounts = true;
        PrivateTmp = true;
        PrivateUsers = cfg.settings.server.port >= 1024;
        ProcSubset = "pid";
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
        RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        SystemCallArchitectures = "native";
        SystemCallFilter = [ "@system-service" "~@privileged" "~@resources" ];
        UMask = "0077";
      };
    };

    networking.firewall.allowedTCPPorts = mkIf cfg.openFirewall [ cfg.settings.server.port ];

    services.nginx = mkIf cfg.nginx.enable {
      enable = true;
      recommendedProxySettings = lib.mkDefault true;
      virtualHosts.${cfg.domain}.locations."/" = {
        proxyPass = "http://${proxyHost}:${toString cfg.settings.server.port}";
      };
    };
  };
}
