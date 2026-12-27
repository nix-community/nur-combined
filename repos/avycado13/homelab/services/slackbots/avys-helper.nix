{
  config,
  lib,
  pkgs,
  ...
}:
let
  service = "avys-helper";
  hl = config.homelab;
  cfg = hl.services.slackbots.${service};
in
{
  options.homelab.services.slackbots.${service} = {
    enable = lib.mkEnableOption "avys-helper slackbot";

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Tailscale IP/hostname where avys-helper actually runs, if not this machine";
    };
    dataDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/${service}";
      description = "Directory to store avys-helper's app checkout and data";
    };
    repository = lib.mkOption {
      type = lib.types.str;
      default = "https://github.com/avycado13/avys-helper.git";
      description = "Git repository to deploy avys-helper from";
    };

    branch = lib.mkOption {
      type = lib.types.str;
      default = "main";
      description = "Git branch to deploy";
    };

    autoUpdate = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Git pull the latest revision of branch on every service restart";
    };

    secretsFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "EnvironmentFile with avys-helper secrets";
    };

  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (lib.mkIf (cfg.host == "127.0.0.1") {
        users.groups.${service} = { };
        users.users.${service} = {
          isSystemUser = true;
          group = service;
          home = cfg.dataDir;
          createHome = true;
        };

        systemd.tmpfiles.rules = [
          "d ${cfg.dataDir} 0755 ${service} ${service} -"
          "d ${cfg.dataDir}/data 0755 ${service} ${service} -"
        ];

        systemd.services.${service} = {
          description = "avys-helper Slackbot";
          wantedBy = [ "multi-user.target" ];
          after = [ "network.target" ];
          path = [
            pkgs.bun
            pkgs.git
          ];

          preStart = ''
            set -e
            if [ -d ${cfg.dataDir}/app/.git ] && [ "$(${lib.getExe pkgs.git} -C ${cfg.dataDir}/app remote get-url origin)" != "${cfg.repository}" ]; then
              rm -rf ${cfg.dataDir}/app
            fi
            if [ ! -d ${cfg.dataDir}/app/.git ]; then
              ${lib.getExe pkgs.git} clone -b ${cfg.branch} ${cfg.repository} ${cfg.dataDir}/app
            fi
            cd ${cfg.dataDir}/app
            ${lib.optionalString cfg.autoUpdate ''
              ${lib.getExe pkgs.git} fetch origin
              ${lib.getExe pkgs.git} reset --hard origin/${cfg.branch}
            ''}
            ${lib.getExe pkgs.bun} install --frozen-lockfile
          '';

          script = ''
            cd ${cfg.dataDir}/app
            exec ${lib.getExe pkgs.bun} run start
          '';

          serviceConfig = {
            Type = "exec";
            User = service;
            Group = service;
            WorkingDirectory = cfg.dataDir;
            Restart = "on-failure";
            RestartSec = "10s";
            TimeoutStartSec = "120s";

            NoNewPrivileges = true;
            ProtectSystem = "strict";
            ProtectHome = true;
            ReadWritePaths = [ cfg.dataDir ];
            PrivateTmp = true;
          }
          // lib.optionalAttrs (cfg.secretsFile != null) {
            EnvironmentFile = cfg.secretsFile;
          };
        };
      })
    ]
  );
}
