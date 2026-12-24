{
  self,
  inputs,
  ...
}:
{
  os.eihort.module =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      realm.workloads.pocket-id = {
        user = config.services.pocket-id.user;
        group = config.services.pocket-id.group;
        isolation = {
          runtimePaths = [ "/run/pocket-id" ];
          allowUnixSockets = [ "/run/postgresql" ];
          hosts."box.nyaw.xyz" = "127.0.0.1";
        };
        ingressGroups = [ config.services.pocket-id.group ];
        ingress = {
          http = {
            port = 11411;
            backend = {
              kind = "unix";
              path = "/run/pocket-id/http.sock";
            };
            service = "pocket-id";
            allow.groups = [ "entry-caddy" ];
          };
          metrics = {
            port = 19464;
            backend = {
              kind = "private-tcp";
              port = 9464;
            };
            service = "pocket-id-metrics";
            allow.identities = [ config.realm.workloads.observability.spiffeID ];
          };
        };
        http.internet = true;
        egress = {
          smtp = {
            service = "smtp-submission";
            localPort = 465;
          };
        };
      };
      realm.workloads.observability.egress.pocket-id = {
        service = "pocket-id-metrics";
      };
      realm.observability.endpoints.pocket-id.socket = "/run/realm/observability/egress/pocket-id.sock";
      # The key of the pool0/enc encryption root sits on the LUKS root.
      systemd.services.zfs-import-pool0.unitConfig.RequiresMountsFor = [ "/persist/keys" ];
      systemd.services.postgresql = {
        # Tablespace pii_ts (database `pii`) on pool0/enc/pg-pii.
        unitConfig.RequiresMountsFor = [ "/pool0/pg-pii" ];
        serviceConfig.ReadWritePaths = [ "/pool0/pg-pii" ];
      };
      # Apply on existing databases as well as on first boot.
      services.postgresql.ensureUsers = [ { name = "pocket-id"; } ];
      systemd.services.postgresql-setup.script = lib.mkAfter ''
        psql -X -d postgres -v ON_ERROR_STOP=1 -c 'GRANT pg_use_reserved_connections TO "pocket-id"'
      '';
      systemd.services.pocket-id = {
        requires = [ "postgresql.target" ];
        after = [ "postgresql.target" ];
        serviceConfig = {
          PrivateNetwork = lib.mkForce true;
          RuntimeDirectory = "pocket-id";
          RestartSec = lib.mkForce "15s";
        };
      };
      # Run GC and filesystem scrubbing on separate nights after the database dump.
      nix.gc.dates = lib.mkForce "Mon *-*-* 02:20:00";
      systemd.timers."btrfs-scrub@".timerConfig.AccuracySec = lib.mkForce "1min";
      imports =
        with self.modules;
        (
          (with generic; [
            data
            fn
          ])
          ++ (with nixos; [
            overlay
            identity
            openssh
            incus
            vaultix
            realm-server
            shared-modules
            users
            sudo
            ephemeral-root-full
            base
            dev
            plugIn
            vxlan-mesh
            unlock-client
            yggdrasil
            scrutiny
            # secureboot
            earlyoom
            # dae
            chrony
            postgresql
            atuin
            misskey
            meilisearch
            vaultwarden
            mautrix-telegram
            synapse
            calibre
            # xray
            immich
            # radicle
            seaweedfs
            prometheus
            grafana

            loki
            alloy
            suricata
            jellyfin
            samba
            ncps
            forgejo
            sept
            virt
            # clickhouse

            # pxe
          ])
        )
        ++ [
          (inputs.nixpkgs + "/nixos/modules/installer/scan/not-detected.nix")
          inputs.nuanmonito.nixosModules.nuanmonito
          inputs.online-exporter.nixosModules.default
        ];

      identity.user = "elen";
      incus.bridgeAddr = "fdcc:3::1/64";
      realm.observability.endpoints.cloudflared.port = 20241;
      realm.observability.endpoints.tg-online.port = 8087;
      # xray.configFile = config.vaultix.secrets.xray-cli.path;

      hardware.facter = {
        reportPath = ../eihort_facter.json;
        detected.dhcp.enable = false;
      };
      system = {
        # This headless machine uses to perform heavy task.
        # Running database and web services.

        stateVersion = "24.11";
      };
      boot = {
        supportedFilesystems = [
          "zfs"
          "ntfs"
        ];
        zfs = {
          devNodes = "/dev/disk/by-id";
          extraPools = [ "pool0" ];
          forceImportRoot = false;
        };

        loader = {
          systemd-boot = {
            enable = true;
            configurationLimit = 4;
          };
          efi = {
            canTouchEfiVariables = true;
            efiSysMountPoint = "/efi";
          };
          timeout = 3;
        };
        blacklistedKernelModules = [
          "intel_oc_wdt"
          "iTCO_wdt"
          "iTCO_vendor_support"
          # Temporarily disabled until encrypted-boot recovery is validated.
          "ipmi_watchdog"
        ];

        kernelParams = [
          # "audit=0"
          # "net.ifnames=0"
          "ia32_emulation=0"
          "zswap.enabled=1"
          "zswap.compressor=lz4"
          "zswap.zpool=zsmalloc"
          "zswap.accept_threshold_percent=70"
          "zswap.shrinker_enabled=1"
        ];

        initrd = {
          compressor = "zstd";
          compressorArgs = [
            "-19"
            "-T0"
          ];

          availableKernelModules = [
            "usb_storage"
            "mpt3sas"
          ];
        };

        kernelPackages = pkgs.linuxPackages;
      };

      zramSwap = {
        enable = false;
        swapDevices = 1;
        memoryPercent = 40;
        algorithm = "zstd";
      };
      systemd = {
        enableEmergencyMode = false;
        settings.Manager = {
          # Temporarily disabled until encrypted-boot recovery is validated.
          RebootWatchdogSec = "0";
          RuntimeWatchdogSec = "0";
        };
      };
      systemd.sockets.sept-proxy = {
        description = "Sept forwarding socket";
        wantedBy = [ "sockets.target" ];
        listenStreams = [ "[::]:1905" ];
        socketConfig = {
          BindIPv6Only = "both";
          FreeBind = true;
        };
      };

      systemd.services.sept-proxy = {
        description = "Forward connections to Sept";
        requires = [ "sept-proxy.socket" ];
        serviceConfig = (import ../../lib/proxy-hardening.nix) // {
          ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd 10.255.0.1:1095";
          DynamicUser = true;
          NoNewPrivileges = true;
          CapabilityBoundingSet = "";
          PrivateTmp = true;
          PrivateDevices = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ProtectProc = "ptraceable";
          ProcSubset = "pid";
          RestrictSUIDSGID = true;
          RestrictNamespaces = true;
          RestrictAddressFamilies = [
            "AF_UNIX"
            "AF_INET"
            "AF_INET6"
          ];
          SystemCallArchitectures = "native";
        };
      };

      # Cloudflare Tunnel origins on host loopback. nftables admits only the
      # cloudflared user, so Caddy may trust Cf-Connecting-IP on 8080 and the
      # PostgreSQL bridge on 15432 is reachable only through the tunnel (where
      # Access requires the Hyperdrive service token). pg_hba then demands
      # TLS and the pii-ro password, read-only on database pii.
      users.users.cloudflared.uid = 967;
      networking.nftables.tables.cloudflared-origins = {
        family = "inet";
        content = ''
          chain output {
            type filter hook output priority filter; policy accept;
            oifname "lo" tcp dport { 8080, 15432 } meta skuid != ${toString config.users.users.cloudflared.uid} reject with tcp reset
          }
        '';
      };
      # PostgreSQL runs in its realm namespace; bridge into its loopback.
      systemd.sockets.pg-cf-pii = {
        wantedBy = [ "sockets.target" ];
        listenStreams = [ "127.0.0.1:15432" ];
      };
      systemd.services.pg-cf-pii = {
        requires = [
          "pg-cf-pii.socket"
          "realm-net-postgresql.service"
        ];
        after = [
          "pg-cf-pii.socket"
          "realm-net-postgresql.service"
        ];
        bindsTo = [ "realm-net-postgresql.service" ];
        unitConfig.JoinsNamespaceOf = "realm-net-postgresql.service";
        serviceConfig = (import ../../lib/proxy-hardening.nix) // {
          ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd 127.0.0.1:5432";
          PrivateNetwork = true;
          DynamicUser = true;
          NoNewPrivileges = true;
          CapabilityBoundingSet = "";
          PrivateTmp = true;
          PrivateDevices = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          RestrictAddressFamilies = [
            "AF_UNIX"
            "AF_INET"
          ];
        };
      };

      services = {
        zfs = {
          autoScrub.enable = true;
          optimization = {
            enable = true;
            # The ARC used to be unbounded (zfs_arc_max unset => c_max = all of
            # RAM) while it also had an 8G floor, so on this 32G box it competed
            # with btrfs page cache and the indexer for memory.
            arcMinGiB = 2;
            arcMaxGiB = 8;
            aggressiveL2ARC = true;
            # PostgreSQL index builds scan large tables on the HDD mirrors.
            disablePrefetch = false;
          };
        };
        rsyncd = {
          enable = true;
          socketActivated = true;
        };
        cloudflared = {
          enable = true;
          edgeDnsOverHttps = true;
          environmentFile = config.vaultix.secrets.cfd.path;
        };
        nuanmonito = {
          enable = true;
          package = inputs.nuanmonito.packages.${pkgs.stdenv.hostPlatform.system}.nuanmonito;
          environmentFile = config.vaultix.secrets.nuan.path;
        };
        target = {
          enable = true;
          # ugly
          config = builtins.fromJSON (builtins.readFile ../target_cfg.json);
        };
        # openiscsi = {
        #   enable = true;
        #   discoverPortal = "ip:3260";
        #   name = "iqn.2005-10.org.nixos.ctl:ntfs-games";
        # };
        rqbit = {
          enable = true;
          location = "/pool0/storage/Downloads";
        };
        # bpftune.enable = true;
        sing-box.enable = true;
        metrics.enable = true;
        online-exporter.instances.zro = {
          environmentFile = config.vaultix.secrets.monitou.path;
        };

        # ranet-discover = {
        #   enable = true;
        #   registry = "/var/lib/garden/registry.json";
        #   key = config.vaultix.secrets.garden_key.path;
        #   interface = "eno1";
        # };
        pocket-id = {
          enable = true;
          settings = {
            APP_URL = "https://oidc.nyaw.xyz";
            UNIX_SOCKET = "/run/pocket-id/http.sock";
            UNIX_SOCKET_MODE = "0660";
            DB_CONNECTION_STRING = "postgresql://pocket-id@localhost/pocketid?host=/run/postgresql&sslmode=disable";
            TRUST_PROXY = true;
            OTEL_METRICS_EXPORTER = "prometheus";
            OTEL_EXPORTER_PROMETHEUS_HOST = "127.0.0.1";
            OTEL_EXPORTER_PROMETHEUS_PORT = 9464;
          };
          environmentFile = config.vaultix.secrets.pocketid.path;
        };

        # online-keeper.instances.sec = {
        #   sessionFile = config.vaultix.secrets.tg-session.path;
        #   environmentFile = config.vaultix.secrets.tg-env.path;
        # };

        btrfs.autoScrub = {
          enable = true;
          interval = "Tue *-*-* 04:20:00";
          fileSystems = [
            "/persist"
          ];
        };

        snapy.instances = [
          {
            name = "persist";
            source = "/persist";
            keep = "2day";
            timerConfig.onCalendar = "hourly";
          }
          {
            name = "var";
            source = "/var";
            keep = "3day";
            timerConfig.onCalendar = "daily";
          }
        ];

      };

      nixpkgs = {
        hostPlatform = "x86_64-linux";
        overlays = [
          self.overlays.default
        ];
        config = {
          allowUnsupportedSystem = true;
          allowUnfree = true;
          permittedInsecurePackages = [
            "olm-3.2.16"
          ];
        };
      };
    };
}
