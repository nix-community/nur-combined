{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.loreserver;

  settingsFormat = pkgs.formats.toml { };

  # loreserver layers `local.toml` from the config directory over its built-in defaults.
  configDir = pkgs.linkFarm "loreserver-config" {
    "local.toml" = settingsFormat.generate "local.toml" cfg.settings;
  };

  stateDir = "/var/lib/loreserver";

  # Upstream's defaults for the network endpoints under `server`. The internal endpoints carry
  # traffic between the servers of a cluster and require mutual TLS.
  endpoints = {
    quic = {
      enabled = true;
      port = 41337;
      protocol = "UDP";
    };
    quic_internal = {
      enabled = false;
      port = 41340;
      protocol = "UDP";
    };
    grpc = {
      enabled = true;
      port = 41337;
      protocol = "TCP";
    };
    grpc_internal = {
      enabled = false;
      port = 41340;
      protocol = "TCP";
    };
    http = {
      enabled = true;
      port = 41339;
      protocol = "TCP";
    };
  };

  enabledPorts =
    protocol:
    lib.unique (
      lib.mapAttrsToList (name: _: cfg.settings.server.${name}.port) (
        lib.filterAttrs (
          name: endpoint: endpoint.protocol == protocol && cfg.settings.server.${name}.enabled
        ) endpoints
      )
    );

  acmeDirectory = config.security.acme.certs.${cfg.useACMEHost}.directory;
  acmeCertificate = {
    cert_file = "/run/credentials/loreserver.service/fullchain.pem";
    pkey_file = "/run/credentials/loreserver.service/key.pem";
  };
in
{
  options.services.loreserver = {
    enable = lib.mkEnableOption "Lore version control server";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../../pkgs/lore-bin { };
      defaultText = lib.literalExpression "nur.repos.merrkry.lore-bin";
      description = "Lore package whose `server` output provides `loreserver`.";
    };

    settings = lib.mkOption {
      inherit (settingsFormat) type;
      default = { };
      example = lib.literalExpression ''
        {
          server.auth.jwk.endpoint = "https://auth.example.com/.well-known/jwks.json";
        }
      '';
      description = ''
        Configuration written to the server's `local.toml`. See the
        [Lore Server configuration reference](https://epicgames.github.io/lore/reference/lore-server-config/).

        The service runs as a dynamic user. Grant it access to files outside the store, such as
        certificates, through `systemd.services.loreserver.serviceConfig.SupplementaryGroups`.
      '';
    };

    useACMEHost = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "lore.example.com";
      description = ''
        Serve QUIC and gRPC over TLS with this certificate from {option}`security.acme.certs`,
        which must be configured separately. The server restarts when the certificate is renewed,
        since it reads certificates only at startup.
      '';
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Open the ports of the enabled QUIC (UDP), gRPC (TCP), and HTTP (TCP) endpoints, including
        the internal endpoints between the servers of a cluster.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.loreserver.settings = lib.mkMerge [
      {
        immutable_store.local.path = lib.mkDefault stateDir;
        mutable_store.local.path = lib.mkDefault stateDir;
        server = lib.mapAttrs (_: endpoint: {
          enabled = lib.mkDefault endpoint.enabled;
          port = lib.mkDefault endpoint.port;
        }) endpoints;
        telemetry.logger.format = lib.mkDefault "text";
      }
      (lib.mkIf (cfg.useACMEHost != null) {
        server.quic.certificate = acmeCertificate;
        server.grpc.certificate = acmeCertificate;
      })
    ];

    security.acme.certs = lib.mkIf (cfg.useACMEHost != null) {
      ${cfg.useACMEHost}.reloadServices = [ "loreserver.service" ];
    };

    networking.firewall = lib.mkIf cfg.openFirewall {
      allowedUDPPorts = enabledPorts "UDP";
      allowedTCPPorts = enabledPorts "TCP";
    };

    systemd.services.loreserver = {
      description = "Lore version control server";
      documentation = [ "https://epicgames.github.io/lore/" ];
      wantedBy = [ "multi-user.target" ];
      after = [
        "network.target"
      ]
      ++ lib.optional (cfg.useACMEHost != null) "acme-${cfg.useACMEHost}.service";
      wants = lib.optional (cfg.useACMEHost != null) "acme-${cfg.useACMEHost}.service";

      serviceConfig = {
        ExecStart = lib.escapeShellArgs [
          (lib.getExe' (lib.getOutput "server" cfg.package) "loreserver")
          "--config"
          configDir
        ];
        Restart = "on-failure";
        LoadCredential = lib.optionals (cfg.useACMEHost != null) [
          "fullchain.pem:${acmeDirectory}/fullchain.pem"
          "key.pem:${acmeDirectory}/key.pem"
        ];

        DynamicUser = true;
        StateDirectory = "loreserver";
        StateDirectoryMode = "0750";
        UMask = "0077";

        AmbientCapabilities = "";
        CapabilityBoundingSet = "";
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
        PrivateDevices = true;
        ProtectClock = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectProc = "invisible";
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        SystemCallArchitectures = "native";
        SystemCallFilter = [
          "@system-service"
          "~@privileged"
        ];
      };
    };
  };
}
