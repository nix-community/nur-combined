{
  flake.modules.nixos.postgresql =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      realm.workloads.postgresql = {
        user = "postgres";
        group = "postgres";
        isolation.runtimePaths = [ "/run/postgresql" ];
        ingress = {
          autopeer = {
            port = 15438;
            backend = {
              kind = "unix";
              path = "/run/postgresql/.s.PGSQL.5432";
              peerUser = "realm-pg-autopeer";
            };
            service = "postgresql-autopeer";
            allow.identities = [ "spiffe://nyaw.xyz/service/autopeer" ];
          };
          artex = {
            port = 15439;
            backend = {
              kind = "unix";
              path = "/run/postgresql/.s.PGSQL.5432";
              peerUser = "realm-pg-artex";
            };
            service = "postgresql-artex";
            allow.workloads = [ "artex" ];
          };
        };
      };
      users.groups.realm-pg = { };
      users.users.realm-pg-autopeer = {
        isSystemUser = true;
        group = "realm-pg";
      };
      users.users.realm-pg-artex = {
        isSystemUser = true;
        group = "realm-pg";
      };

      realm.observability.endpoints.postgres.port = config.services.prometheus.exporters.postgres.port;
      services.prometheus.exporters.postgres = {
        enable = true;
        listenAddress = "127.0.0.1";
        runAsLocalSuperUser = true;
      };
      # Failed logins never reach pg_stat_activity. Count the server's slot
      # errors even when the exporter cannot open a database connection.
      # DynamicUser with RuntimeDirectoryPreserve puts files behind /run/private,
      # which node_exporter cannot traverse between runs.
      users.groups.postgresql-metrics = { };
      users.users.postgresql-metrics = {
        isSystemUser = true;
        group = "postgresql-metrics";
      };
      services.prometheus.exporters.node.extraFlags = [
        "--collector.textfile.directory=/run/postgresql-rejections"
      ];
      systemd.timers.postgresql-rejections = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "minutely";
          AccuracySec = "5s";
        };
      };
      systemd.services.postgresql-rejections = {
        serviceConfig = {
          Type = "oneshot";
          User = "postgresql-metrics";
          SupplementaryGroups = [ "systemd-journal" ];
          RuntimeDirectory = "postgresql-rejections";
          RuntimeDirectoryMode = "0755";
          UMask = "0022";
          RuntimeDirectoryPreserve = "yes";
          PrivateNetwork = true;
        };
        script = ''
          set -o pipefail
          cd "$RUNTIME_DIRECTORY"
          ${pkgs.systemd}/bin/journalctl -q -u postgresql.service --since '5 minutes ago' -o cat --no-pager |
            ${pkgs.gawk}/bin/awk '/FATAL:.*(remaining connection slots|too many clients already|too many connections for (role|database))/ { n++ }
              END { print "postgresql_connection_rejections_last_5m", n+0 }' > rejections.tmp
          mv rejections.tmp rejections.prom
        '';
      };
      systemd.services.postgresql = {
        # PostgreSQL reads these file paths only at startup.
        restartTriggers = [
          config.services.postgresql.settings.hba_file
          config.services.postgresql.settings.ident_file
        ];
        serviceConfig = {
          LoadCredential = map config.fn.genCredPath [
            "nyaw.cert"
            "nyaw.key"
          ];
          # Socket consumers bind-mount this directory into private /run trees.
          # Keep its inode across stops, restarts, and automatic recovery.
          RuntimeDirectoryPreserve = "yes";
        };
      };
      services.postgresql = {
        enable = true;
        package = pkgs.postgresql_17_jit;
        extensions = ps: [
          ps.pgvector
          ps.vectorchord
        ];
        enableTCPIP = false;
        settings = {
          # Loopback of PostgreSQL's private namespace. The only way in from the
          # host is the pg-cf-pii bridge in mod/hosts/eihort.nix.
          listen_addresses = lib.mkForce "127.0.0.1";
          # Hyperdrive requires TLS and verifies the *.nyaw.xyz certificate.
          ssl = true;
          ssl_min_protocol_version = "TLSv1.2";
          ssl_cert_file = "/run/credentials/postgresql.service/nyaw.cert";
          ssl_key_file = "/run/credentials/postgresql.service/nyaw.key";
          allow_alter_system = false;
          port = 5432;
          wal_buffers = "16MB";
          work_mem = "12MB";
          idle_in_transaction_session_timeout = "5min";
          huge_pages = "try";
          max_worker_processes = 8;
          max_parallel_workers_per_gather = 2;
          max_parallel_workers = 6;
          max_parallel_maintenance_workers = 2;
          max_connections = 200;
          superuser_reserved_connections = 5;
          reserved_connections = 5;
          shared_buffers = "8GB";
          effective_cache_size = "20GB";
          maintenance_work_mem = "1GB";
          autovacuum_work_mem = "256MB";
          checkpoint_completion_target = 0.9;
          default_statistics_target = 100;
          random_page_cost = 1.1;
          effective_io_concurrency = 200;
          min_wal_size = "2GB";
          max_wal_size = "8GB";
          shared_preload_libraries = "vchord.so,pg_stat_statements";
          "pg_stat_statements.track" = "top";
          search_path = "\"$user\", public, vectors";
        };

        # map_name connect_unix_user db_user
        identMap = ''
          local-vaultwarden vaultwarden vault
          local-seaweedfs seaweedfs seaweed
          realm-autopeer realm-pg-autopeer dn42
          realm-artex realm-pg-artex artex
        '';
        # type db db_user auth_type map
        authentication = lib.mkForce ''
          local vaultwarden vault peer map=local-vaultwarden
          local seaweedfs seaweed peer map=local-seaweedfs
          local dn42abhoth,dn42nodens,dn42yidhra dn42 peer map=realm-autopeer
          local artex artex peer map=realm-artex
          hostssl pii pii-ro 127.0.0.1/32 scram-sha-256
          local all all peer
        '';
      };
    };
}
