{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (pkgs.stdenv.hostPlatform) isLinux isDarwin;

  cfg = config.services.bw-ssh-agent-filter;

  name = "bw-ssh-agent-filter";
  bin = lib.getExe cfg.package;

  args = [
    "-listen=${cfg.listen}"
    "-keys=${keysFile}"
  ]
  ++ lib.optional (cfg.upstream != "") "-upstream=${cfg.upstream}"
  ++ lib.optional cfg.auth "-auth"
  ++ cfg.extraArgs;
  keysFile =
    if cfg.configFile != null then
      cfg.configFile
    else
      pkgs.writeText "bw-ssh-agent-filter-config" cfg.config;
in
{
  options.services.bw-ssh-agent-filter = {
    enable = lib.mkEnableOption "bw-ssh-agent-filter service";

    package = lib.mkPackageOption pkgs name { };

    config = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Configuration for the bw-ssh-agent-filter service.";
    };

    configFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Path to the configuration file.";
    };

    upstream = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "The upstream SSH agent socket to connect to.";
    };

    listen = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/.ssh/bw-agent-proxy.sock";
      defaultText = lib.literalExpression "\${config.home.homeDirectory}/.ssh/bw-agent-proxy.sock";
      description = "The socket path where bw-ssh-agent-filter will listen for SSH agent connections.";
    };

    auth = lib.mkEnableOption "native system authentication before SSH signing";

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional command line arguments to pass to bw-ssh-agent-filter.";
    };
  };
  config = lib.mkMerge [
    (lib.mkIf (isLinux && cfg.enable) {
      systemd.user.services.${name} = {
        Service = {
          ExecStartPre = "${lib.getExe' pkgs.coreutils "rm"} -f ${lib.escapeShellArg cfg.listen}";
          ExecStart = lib.escapeShellArgs ([ bin ] ++ args);
          Restart = "on-failure";

          NoNewPrivileges = true;
          PrivateTmp = true;
          PrivateDevices = true;
          ProtectSystem = "strict";
          ProtectProc = "invisible";
          ProcSubset = "pid";
          RestrictAddressFamilies = [ "AF_UNIX" ];
          RestrictNamespaces = true;
          RestrictRealtime = true;
          LockPersonality = true;
          MemoryDenyWriteExecute = true;
          CapabilityBoundingSet = "";
          SystemCallArchitectures = "native";
          # OpenSSH ssh-agent calls prlimit64/setrlimit, which @resources blocks.
          SystemCallFilter = [
            "@system-service"
            "~@privileged"
          ];
          ReadWritePaths = [
            (dirOf cfg.listen)
          ]
          # Prefix with '-' so systemd does not fail if the upstream socket does not exist yet.
          ++ lib.optional (cfg.upstream != "") "-${cfg.upstream}";
        };

        Install.WantedBy = [ "default.target" ];
      };
    })

    (lib.mkIf (isDarwin && cfg.enable) {
      launchd.agents.${name} = {
        enable = true;
        config =
          let
            script = pkgs.writeShellScript "${name}-launcher" ''
              rm -f ${lib.escapeShellArg cfg.listen}
              exec ${lib.escapeShellArgs ([ bin ] ++ args)}
            '';
          in
          {
            ProgramArguments = [ (toString script) ];
            RunAtLoad = true;
            KeepAlive = true;
            StandardOutPath = "${config.home.homeDirectory}/Library/Logs/${name}.stdout.log";
            StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/${name}.stderr.log";
          };
      };
    })
  ];
}
