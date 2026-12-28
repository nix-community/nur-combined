{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib)
    # keep-sorted start
    escapeShellArgs
    filterAttrsRecursive
    getExe
    mkEnableOption
    mkIf
    mkOption
    mkPackageOption
    optional
    types
    # keep-sorted end
    ;

  inherit (types)
    # keep-sorted start
    attrs
    attrsOf
    bool
    enum
    ints
    listOf
    nullOr
    numbers
    path
    port
    str
    submodule
    # keep-sorted end
    ;

  cfg = config.services.dns-exporter;

  configFormat = pkgs.formats.yaml { };

  rrValidatorType = submodule {
    freeformType = attrs;
    options = {
      fail_if_matches_regexp = mkOption {
        description = "Regexes that fail the query if any of them matches an RR";
        type = listOf str;
        default = [ ];
      };
      fail_if_all_match_regexp = mkOption {
        description = "Regexes that fail the query if all of them match an RR";
        type = listOf str;
        default = [ ];
      };
      fail_if_not_matches_regexp = mkOption {
        description = "Regexes that fail the query if any RR does not match one of them";
        type = listOf str;
        default = [ ];
      };
      fail_if_none_matches_regexp = mkOption {
        description = "Regexes that fail the query if no RR matches any of them";
        type = listOf str;
        default = [ ];
      };
      fail_if_count_eq = mkOption {
        description = "Fail the query if the number of RRs equals this value";
        type = nullOr ints.unsigned;
        default = null;
      };
      fail_if_count_ne = mkOption {
        description = "Fail the query if the number of RRs does not equal this value";
        type = nullOr ints.unsigned;
        default = null;
      };
      fail_if_count_lt = mkOption {
        description = "Fail the query if the number of RRs is less than this value";
        type = nullOr ints.unsigned;
        default = null;
      };
      fail_if_count_gt = mkOption {
        description = "Fail the query if the number of RRs is greater than this value";
        type = nullOr ints.unsigned;
        default = null;
      };
    };
  };

  rfValidatorType = submodule {
    freeformType = attrs;
    options = {
      fail_if_any_present = mkOption {
        description = "Response flags that fail the query if any of them are present";
        type = listOf str;
        default = [ ];
      };
      fail_if_all_present = mkOption {
        description = "Response flags that fail the query if all of them are present";
        type = listOf str;
        default = [ ];
      };
      fail_if_any_absent = mkOption {
        description = "Response flags that fail the query if any of them are absent";
        type = listOf str;
        default = [ ];
      };
      fail_if_all_absent = mkOption {
        description = "Response flags that fail the query if all of them are absent";
        type = listOf str;
        default = [ ];
      };
    };
  };

  moduleType = submodule {
    freeformType = attrs;
    options = {
      collect_ttl = mkOption {
        description = "Whether to collect per-RR TTL metrics";
        type = bool;
        default = true;
      };
      collect_ttl_rr_value_length = mkOption {
        description = "Maximum length of the rr_value label in TTL metrics";
        type = ints.unsigned;
        default = 50;
      };
      connection_reuse = mkOption {
        description = "Whether to reuse existing connections";
        type = bool;
        default = false;
      };
      edns = mkOption {
        description = "Whether to enable EDNS0";
        type = bool;
        default = true;
      };
      edns_do = mkOption {
        description = "Whether to enable the EDNS0 DO flag";
        type = bool;
        default = false;
      };
      edns_nsid = mkOption {
        description = "Whether to enable the EDNS0 NSID option";
        type = bool;
        default = true;
      };
      edns_bufsize = mkOption {
        description = "EDNS0 buffer size";
        type = ints.unsigned;
        default = 1232;
      };
      edns_pad = mkOption {
        description = "EDNS0 padding size";
        type = ints.unsigned;
        default = 0;
      };
      family = mkOption {
        description = "Address family used when resolving the DNS server hostname";
        type = enum [
          "ipv4"
          "ipv6"
        ];
        default = "ipv6";
      };
      ip = mkOption {
        description = "IP address to use instead of resolving a hostname from server";
        type = nullOr str;
        default = null;
        example = "192.0.2.53";
      };
      protocol = mkOption {
        description = "Protocol to use for the DNS query";
        type = enum [
          "udp"
          "tcp"
          "udptcp"
          "dot"
          "doh"
          "doh3"
          "doq"
        ];
        default = "udp";
      };
      proxy = mkOption {
        description = "Proxy URL to use for the DNS query";
        type = nullOr str;
        default = null;
        example = "socks5://127.0.0.1:1080";
      };
      query_class = mkOption {
        description = "Query class";
        type = enum [
          "IN"
          "CHAOS"
        ];
        default = "IN";
      };
      query_name = mkOption {
        description = "Name to use in the DNS query";
        type = nullOr str;
        default = null;
        example = "example.com";
      };
      query_type = mkOption {
        description = "Type to use in the DNS query";
        type = str;
        default = "A";
        example = "AAAA";
      };
      recursion_desired = mkOption {
        description = "Whether to set the RD flag in the DNS query";
        type = bool;
        default = true;
      };
      server = mkOption {
        description = "DNS server to use";
        type = nullOr str;
        default = null;
        example = "dns.google";
      };
      timeout = mkOption {
        description = "Query timeout in seconds";
        type = numbers.positive;
        default = 5.0;
        example = 2;
      };
      validate_answer_rrs = mkOption {
        description = "Validation rules for the ANSWER section of the DNS response";
        type = nullOr rrValidatorType;
        default = null;
      };
      validate_authority_rrs = mkOption {
        description = "Validation rules for the AUTHORITY section of the DNS response";
        type = nullOr rrValidatorType;
        default = null;
      };
      validate_additional_rrs = mkOption {
        description = "Validation rules for the ADDITIONAL section of the DNS response";
        type = nullOr rrValidatorType;
        default = null;
      };
      validate_response_flags = mkOption {
        description = "Validation rules for the response flags";
        type = nullOr rfValidatorType;
        default = null;
      };
      valid_rcodes = mkOption {
        description = "RCODEs to consider valid";
        type = listOf str;
        default = [ "NOERROR" ];
      };
      verify_certificate = mkOption {
        description = "Whether to verify certificates for encrypted protocols";
        type = bool;
        default = true;
      };
      verify_certificate_path = mkOption {
        description = "Path to a custom CA file or directory used with encrypted protocols";
        type = nullOr str;
        default = null;
        example = "/etc/ssl/certs/ca-certificates.crt";
      };
    };
  };
in
{
  options.services.dns-exporter = {
    enable = mkEnableOption "dns-exporter, a multi-target Prometheus exporter with an exclusive focus on DNS monitoring";
    package = mkPackageOption pkgs "dns-exporter" { };
    openFirewall = mkEnableOption "opening the firewall for dns-exporter";
    listenAddress = mkOption {
      description = "IP address to listen on";
      type = str;
      default = "127.0.0.1";
      example = "0.0.0.0";
    };
    port = mkOption {
      description = "Port to listen on";
      type = port;
      default = 15353;
      example = 12345;
    };
    logLevel = mkOption {
      description = "Logging level";
      type = enum [
        "DEBUG"
        "INFO"
        "WARNING"
        "ERROR"
        "CRITICAL"
      ];
      default = "INFO";
    };
    connection = {
      maxAgeSeconds = mkOption {
        description = "Maximum age in seconds for connection reuse entries, 0 to never expire by age";
        type = ints.unsigned;
        default = 0;
        example = 3600;
      };
      maxIdleSeconds = mkOption {
        description = "Maximum idle time in seconds for connection reuse entries, 0 to never expire by idle time";
        type = ints.unsigned;
        default = 3600;
        example = 600;
      };
      cleanupIntervalSeconds = mkOption {
        description = "Interval in seconds between connection reuse housekeeping runs, 0 to disable housekeeping";
        type = ints.unsigned;
        default = 600;
        example = 300;
      };
    };
    environmentFile = mkOption {
      description = ''
        File that contains environment variables for dns-exporter. This file may be used for secrets.

        ::: {.note}
        For example set `DNSEXP_CONNECTION_LABEL` to enable the `connection` label.
        :::
      '';
      type = nullOr path;
      default = null;
      example = "/run/secrets/dns-exporter.env";
    };
    configFile = mkOption {
      description = "File that contains the exporter config, overrides {option}`services.dns-exporter.settings`!";
      type = nullOr path;
      default =
        if cfg.settings.modules == { } then
          null
        else
          configFormat.generate "dns-exporter.yaml" (
            filterAttrsRecursive (_: value: value != null) cfg.settings
          );
      defaultText = "<<generated YAML from services.dns-exporter.settings>>";
      example = "/path/to/dns_exporter.yml";
    };
    settings = mkOption {
      description = ''
        dns-exporter config. Only the `modules` key is read by dns-exporter.

        ::: {.warning}
        These settings will be world-readable, do not use for secrets!
        Instead, specify a secret environment file in {option}`services.dns-exporter.environmentFile`.
        :::
      '';
      type = submodule {
        freeformType = attrs;
        options.modules = mkOption {
          description = "Named modules that can be selected with the `module` query parameter";
          type = attrsOf moduleType;
          default = { };
          example = {
            udp = {
              protocol = "udp";
              server = "dns.google";
              query_name = "example.com";
              query_type = "A";
              validate_answer_rrs.fail_if_count_ne = 1;
            };
          };
        };
      };
      default = { };
    };
  };

  config = mkIf cfg.enable {
    networking.firewall.allowedTCPPorts = optional cfg.openFirewall cfg.port;

    systemd.services.dns-exporter = {
      description = "dns-exporter, a multi-target Prometheus exporter with an exclusive focus on DNS monitoring";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      restartTriggers = optional (cfg.configFile != null) cfg.configFile;
      serviceConfig = {
        Type = "simple";
        ExecStart = escapeShellArgs (
          [
            (getExe cfg.package)
            "--listen-ip"
            cfg.listenAddress
            "--port"
            (toString cfg.port)
            "--log-level"
            cfg.logLevel
            "--connection-max-age-seconds"
            (toString cfg.connection.maxAgeSeconds)
            "--connection-max-idle-seconds"
            (toString cfg.connection.maxIdleSeconds)
            "--connection-cleanup-interval-seconds"
            (toString cfg.connection.cleanupIntervalSeconds)
          ]
          ++ optional (cfg.configFile != null) "--config-file"
          ++ optional (cfg.configFile != null) (toString cfg.configFile)
        );
        EnvironmentFile = cfg.environmentFile;
        DynamicUser = true;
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
