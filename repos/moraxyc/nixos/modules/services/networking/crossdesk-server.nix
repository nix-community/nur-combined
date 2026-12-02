{
  config,
  options,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.crossdesk-server;

  # crossdesk-server hardcodes its state, certificate and log locations
  certDir = "/var/lib/crossdesk/certs";
  certFile = "${certDir}/api.crossdesk.cn_bundle.crt";
  keyFile = "${certDir}/api.crossdesk.cn.key";
  acmeDir = config.security.acme.certs.${cfg.useACMEHost}.directory;

  toEnvValue = value: if lib.isBool value then lib.boolToString value else toString value;

  installACMECert = pkgs.writeShellScript "crossdesk-server-install-acme-cert" ''
    install -D -m 0640 -o crossdesk-server -g crossdesk-server ${acmeDir}/fullchain.pem ${certFile}
    install -D -m 0600 -o crossdesk-server -g crossdesk-server ${acmeDir}/key.pem ${keyFile}
  '';

  generateSelfSignedCert = pkgs.writeShellScript "crossdesk-server-generate-cert" ''
    if [ ! -s ${keyFile} ] || [ ! -s ${certFile} ]; then
      ${lib.getExe' cfg.package "crossdesk-server-generate-certs"} ${lib.escapeShellArg cfg.settings.EXTERNAL_IP} ${certDir}
    fi
  '';
in
{
  meta.maintainers = with lib.maintainers; [ moraxyc ];

  options.services.crossdesk-server = {
    enable = lib.mkEnableOption "CrossDesk Server, the signaling server for CrossDesk";

    package = lib.mkPackageOption pkgs "crossdesk-server" { };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to open the signaling port, or the nginx HTTP and HTTPS ports
        with {option}`services.crossdesk-server.configureNginx`, and with
        {option}`services.crossdesk-server.coturn.enable` the TURN port and
        relay port range.
      '';
    };

    configureNginx = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to proxy the signaling service through an nginx virtual host
        for {option}`services.crossdesk-server.domain`. Configure TLS on that
        virtual host, for example with `enableACME` and `forceSSL`, since
        clients only connect over WSS. Clients then use port 443.

        crossdesk-server reads neither forwarded headers nor the PROXY
        protocol, so behind nginx every client comes from 127.0.0.1. The
        per-source authentication and handshake limits are therefore raised to
        their maximums by default; the global limits still apply.
      '';
    };

    domain = lib.mkOption {
      type = lib.types.str;
      default = "localhost";
      example = "crossdesk.example.org";
      description = "Domain name of the nginx virtual host.";
    };

    useACMEHost = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "crossdesk.example.org";
      description = ''
        Host of a {option}`security.acme.certs` entry to serve instead of a
        self-signed certificate. Clients then connect with this name and do not
        need to import a root certificate.

        Without it, a self-signed root and server certificate for
        {option}`services.crossdesk-server.settings.EXTERNAL_IP` are generated on first
        start. Clients must import
        /var/lib/crossdesk/certs/api.crossdesk.cn_root.crt.
      '';
    };

    authSecretFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      example = "/run/secrets/crossdesk-turn-secret";
      description = ''
        File with the secret shared by the signaling server and the TURN server
        to issue TURN credentials, for example from `openssl rand -hex 32`.
        Required with {option}`services.crossdesk-server.coturn.enable`.
      '';
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      example = "/run/secrets/crossdesk-server.env";
      description = ''
        Environment file read by systemd, for secrets such as `ADMIN_USERNAME`
        and `ADMIN_PASSWORD`, which together enable the dashboard at /admin.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType =
          with lib.types;
          attrsOf (
            nullOr (oneOf [
              bool
              int
              str
            ])
          );

        options = {
          EXTERNAL_IP = lib.mkOption {
            type = lib.types.str;
            example = "203.0.113.10";
            description = ''
              Public IP address of the server. The self-signed certificate names
              this address, and clients get it as the default STUN/TURN host.
            '';
          };

          CROSSDESK_SERVER_PORT = lib.mkOption {
            type = lib.types.port;
            default = 9099;
            description = ''
              TCP port of the WSS signaling service and the admin dashboard.
              Passed to crossdesk-server as its argument, as upstream `start.sh`
              does.
            '';
          };

          COTURN_PORT = lib.mkOption {
            type = lib.types.port;
            default = 3478;
            description = ''
              Port of the TURN server announced to clients, and the TCP and UDP
              port of coturn with {option}`services.crossdesk-server.coturn.enable`.
            '';
          };
        };
      };
      default = { };
      example = {
        EXTERNAL_IP = "203.0.113.10";
        COTURN_PUBLIC_HOST = "turn.example.org";
        CROSSDESK_OFFLINE_RETENTION_DAYS = 90;
      };
      description = ''
        Environment variables for crossdesk-server, such as connection limits
        and retention periods. See the upstream `.env.example` for the
        variables. Variables set to `null` are left unset.
      '';
    };

    coturn = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Whether to configure {option}`services.coturn` as the TURN relay for
          CrossDesk. This takes over the single coturn instance of the machine,
          so it cannot serve other applications at the same time.
        '';
      };

      minPort = lib.mkOption {
        type = lib.types.port;
        default = 50000;
        description = "First UDP port of the relay range.";
      };

      maxPort = lib.mkOption {
        type = lib.types.port;
        default = 60000;
        description = "Last UDP port of the relay range.";
      };

      internalIp = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "10.0.0.5";
        description = ''
          Private address that {option}`services.crossdesk-server.settings.EXTERNAL_IP`
          is mapped to behind NAT. coturn then listens and relays on this
          address. Leave unset when the public address is assigned locally.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        assertions = [
          {
            assertion = cfg.coturn.enable -> cfg.authSecretFile != null;
            message = "services.crossdesk-server.coturn.enable requires services.crossdesk-server.authSecretFile.";
          }
          {
            assertion =
              cfg.coturn.enable -> lib.length options.services.coturn.enable.definitionsWithLocations == 1;
            message = "services.crossdesk-server.coturn.enable takes over services.coturn, which is also enabled in: ${
              lib.concatMapStringsSep ", " (def: def.file) options.services.coturn.enable.definitionsWithLocations
            }";
          }
        ];

        users.users.crossdesk-server = {
          isSystemUser = true;
          group = "crossdesk-server";
        };
        users.groups.crossdesk-server = { };

        systemd.services.crossdesk-server = {
          description = "CrossDesk Server";
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          wantedBy = [ "multi-user.target" ];

          environment = lib.mapAttrs (_: toEnvValue) (lib.filterAttrs (_: v: v != null) cfg.settings);

          script =
            lib.optionalString (cfg.authSecretFile != null) ''
              COTURN_AUTH_SECRET="$(< "$CREDENTIALS_DIRECTORY/auth-secret")"
              export COTURN_AUTH_SECRET
            ''
            + ''
              exec ${lib.getExe cfg.package} ${toString cfg.settings.CROSSDESK_SERVER_PORT}
            '';

          serviceConfig = {
            User = "crossdesk-server";
            Group = "crossdesk-server";
            EnvironmentFile = lib.mkIf (cfg.environmentFile != null) cfg.environmentFile;
            LoadCredential = lib.mkIf (cfg.authSecretFile != null) "auth-secret:${cfg.authSecretFile}";
            StateDirectory = [
              "crossdesk"
              "crossdesk/certs"
              "crossdesk/db"
            ];
            StateDirectoryMode = "0700";
            LogsDirectory = "crossdesk";
            LogsDirectoryMode = "0700";
            Restart = "on-failure";
            LimitNOFILE = 32768;
            UMask = "0077";

            AmbientCapabilities = lib.mkIf (cfg.settings.CROSSDESK_SERVER_PORT < 1024) [
              "CAP_NET_BIND_SERVICE"
            ];
            CapabilityBoundingSet =
              if cfg.settings.CROSSDESK_SERVER_PORT < 1024 then [ "CAP_NET_BIND_SERVICE" ] else [ "" ];
            DevicePolicy = "closed";
            LockPersonality = true;
            MemoryDenyWriteExecute = true;
            NoNewPrivileges = true;
            PrivateDevices = true;
            PrivateTmp = true;
            ProtectClock = true;
            ProtectControlGroups = true;
            ProtectHome = true;
            ProtectHostname = true;
            ProtectKernelLogs = true;
            ProtectKernelModules = true;
            ProtectKernelTunables = true;
            ProtectProc = "invisible";
            ProtectSystem = "strict";
            RestrictAddressFamilies = [
              "AF_INET"
              "AF_INET6"
              "AF_UNIX"
            ];
            RestrictNamespaces = true;
            RestrictRealtime = true;
            RestrictSUIDSGID = true;
            SystemCallArchitectures = "native";
            SystemCallFilter = [
              "@system-service"
              "~@privileged"
            ];
          };
        };

        networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall (
          if cfg.configureNginx then
            [
              80
              443
            ]
          else
            [ cfg.settings.CROSSDESK_SERVER_PORT ]
        );
      }

      (lib.mkIf cfg.configureNginx {
        # Every client reaches the server from 127.0.0.1 through nginx
        services.crossdesk-server.settings = lib.mapAttrs (_: lib.mkDefault) {
          CROSSDESK_AUTH_SOURCE_CAPACITY = 4096;
          CROSSDESK_AUTH_SOURCE_PER_MINUTE = 6000;
          CROSSDESK_HANDSHAKE_SOURCE_CONCURRENCY = 4096;
          CROSSDESK_HANDSHAKE_SOURCE_PER_MINUTE = 60000;
        };

        services.nginx = {
          enable = lib.mkDefault true;
          virtualHosts.${cfg.domain}.locations."/" = {
            proxyPass = "https://127.0.0.1:${toString cfg.settings.CROSSDESK_SERVER_PORT}";
            recommendedProxySettings = true;
            proxyWebsockets = true;
          };
        };
      })

      (lib.mkIf (cfg.useACMEHost == null) {
        # A separate unit so coturn can wait for the certificate too
        systemd.services.crossdesk-server-cert = {
          description = "CrossDesk Server self-signed certificate";
          requiredBy = [ "crossdesk-server.service" ] ++ lib.optional cfg.coturn.enable "coturn.service";
          before = [ "crossdesk-server.service" ] ++ lib.optional cfg.coturn.enable "coturn.service";
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            User = "crossdesk-server";
            Group = "crossdesk-server";
            ExecStart = generateSelfSignedCert;
            StateDirectory = [
              "crossdesk"
              "crossdesk/certs"
            ];
            StateDirectoryMode = "0700";
            UMask = "0077";
          };
        };
      })

      (lib.mkIf (cfg.useACMEHost != null) {
        systemd.services.crossdesk-server = {
          wants = [ "acme-${cfg.useACMEHost}.service" ];
          after = [ "acme-${cfg.useACMEHost}.service" ];
          serviceConfig = {
            ExecStartPre = "+${installACMECert}";
            # crossdesk-server reloads the certificate when the files change
            ExecReload = "+${installACMECert}";
          };
        };
        security.acme.certs.${cfg.useACMEHost}.reloadServices = [
          "crossdesk-server.service"
        ]
        ++ lib.optional cfg.coturn.enable "coturn.service";
      })

      (lib.mkIf cfg.coturn.enable {
        # Mirrors the coturn command line in upstream compose.yaml
        services.coturn = {
          enable = true;
          listening-port = cfg.settings.COTURN_PORT;
          listening-ips = lib.optional (cfg.coturn.internalIp != null) cfg.coturn.internalIp;
          relay-ips = lib.optional (cfg.coturn.internalIp != null) cfg.coturn.internalIp;
          min-port = cfg.coturn.minPort;
          max-port = cfg.coturn.maxPort;
          use-auth-secret = true;
          static-auth-secret-file = "/run/credentials/coturn.service/auth-secret";
          realm = "crossdesk";
          cert = "/run/credentials/coturn.service/cert";
          pkey = "/run/credentials/coturn.service/key";
          no-cli = true;
          extraConfig = ''
            external-ip=${cfg.settings.EXTERNAL_IP}${
              lib.optionalString (cfg.coturn.internalIp != null) "/${cfg.coturn.internalIp}"
            }
            fingerprint
            no-multicast-peers
            denied-peer-ip=10.0.0.0-10.255.255.255
            denied-peer-ip=172.16.0.0-172.31.255.255
            denied-peer-ip=192.168.0.0-192.168.255.255
            denied-peer-ip=169.254.0.0-169.254.255.255
          '';
        };

        systemd.services.coturn = {
          wants = lib.optional (cfg.useACMEHost != null) "acme-${cfg.useACMEHost}.service";
          after = lib.optional (cfg.useACMEHost != null) "acme-${cfg.useACMEHost}.service";
          serviceConfig.LoadCredential = [
            "auth-secret:${cfg.authSecretFile}"
          ]
          ++ (
            if cfg.useACMEHost == null then
              [
                "cert:${certFile}"
                "key:${keyFile}"
              ]
            else
              [
                "cert:${acmeDir}/fullchain.pem"
                "key:${acmeDir}/key.pem"
              ]
          );
        };

        networking.firewall = lib.mkIf cfg.openFirewall {
          allowedTCPPorts = [ cfg.settings.COTURN_PORT ];
          allowedUDPPorts = [ cfg.settings.COTURN_PORT ];
          allowedUDPPortRanges = [
            {
              from = cfg.coturn.minPort;
              to = cfg.coturn.maxPort;
            }
          ];
        };
      })
    ]
  );
}
