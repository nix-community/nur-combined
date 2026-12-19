{
  flake.modules.nixos.forgejo =
    {
      config,
      lib,
      ...
    }:
    let
      cfg = config.services.forgejo;
      srv = cfg.settings.server;
    in
    {
      realm.workloads.forgejo = {
        http = {
          internet = true;
          gateway = {
            ref = "eihort";
            resolveHosts = [
              "s3.nyaw.xyz"
              "oidc.nyaw.xyz"
              "git.nyaw.xyz"
            ];
          };
        };
        isolation = {
          runtimePaths = [ "/run/forgejo" ];
          allowUnixSockets = [ "/run/postgresql" ];
          hosts."box.nyaw.xyz" = "127.0.0.1";
        };
        ingressGroups = [ "forgejo" ];
        ingress.http = {
          port = 16462;
          backend = {
            kind = "unix";
            path = "/run/forgejo/forgejo.sock";
          };
          service = "forgejo";
          allow.groups = [ "entry-caddy" ];
        };
        egress = {
          smtp = {
            service = "smtp-submission";
            localPort = 465;
          };
        };
      };
      systemd.services.forgejo.restartTriggers = [ config.fn.pki.root_file ];
      services.forgejo = {
        enable = true;
        database.type = "postgres";
        lfs.enable = true;
        settings = {
          server = {
            DOMAIN = "git.nyaw.xyz";
            ROOT_URL = "https://${srv.DOMAIN}/";
            PROTOCOL = "http+unix";
            HTTP_ADDR = "/run/forgejo/forgejo.sock";
            UNIX_SOCKET_PERMISSION = "660";
            DISABLE_SSH = true;
          };
          service = {
            DISABLE_REGISTRATION = false;
            REGISTER_EMAIL_CONFIRM = true;
            REGISTER_MANUAL_CONFIRM = true;
          };
          actions = {
            ENABLED = true;
          };
          mailer = {
            ENABLED = true;
            SMTP_ADDR = "box.nyaw.xyz";
            SMTP_PORT = 465;
            PROTOCOL = "smtps";
            FROM = "forgejo admin of nyaw <forgejo@nyaw.xyz>";
            USER = "forgejo@nyaw.xyz";
          };
          storage = {
            STORAGE_TYPE = "minio";
            MINIO_USE_SSL = true;
            MINIO_ENDPOINT = "s3.nyaw.xyz";
            MINIO_BUCKET = "forgejo";
            MINIO_LOCATION = "ap-east-1";
          };
        };
        secrets = {
          mailer.PASSWD = config.vaultix.secrets.forgejo-mailer-pwd.path;
          storage.MINIO_SECRET_ACCESS_KEY = config.vaultix.secrets.forgejo-s3-key.path;
          storage.MINIO_ACCESS_KEY_ID = config.vaultix.secrets.forgejo-s3-id.path;
        };
      };
      vaultix.secrets = {
        forgejo-mailer-pwd = {
          mode = "400";
          owner = "forgejo";
        };
        forgejo-runner-connection-token = { };
        forgejo-s3-id = {
          mode = "400";
          owner = "forgejo";
        };
        forgejo-s3-key = {
          mode = "400";
          owner = "forgejo";
        };
      };
      services.forgejo-runner.instances.default = {
        enable = true;
        settings = {
          server.connections.default = {
            url = "https://git.nyaw.xyz";
            uuid = "fe6450f3-4bf9-4e36-a197-32f2c4e7d670";
          };
          runner.labels = [
            "ubuntu-latest:docker://node:16-bullseye"
            "ubuntu-22.04:docker://node:16-bullseye"
            "ubuntu-20.04:docker://node:16-bullseye"
            "ubuntu-18.04:docker://node:16-buster"
          ];
        };
        secrets.server.connections.default.token_url =
          config.vaultix.secrets.forgejo-runner-connection-token.path;
      };
      systemd.services.forgejo-runner-default = {
        requires = [ "vaultix-activate.service" ];
        after = [
          "vaultix-activate.service"
        ]
        ++ lib.optional config.virtualisation.podman.enable "podman.socket";
        environment = lib.mkIf config.virtualisation.podman.enable {
          DOCKER_HOST = "unix:///run/podman/podman.sock";
        };
      };
    };
}
