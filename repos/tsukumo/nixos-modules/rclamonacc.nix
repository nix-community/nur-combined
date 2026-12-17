{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.rclamonacc;

  rclamonacc-pkg = cfg.package;

  configFile = pkgs.writeText "rclamonacc.json" (builtins.toJSON cfg.settings);
in
{
  options.services.rclamonacc = {
    enable = lib.mkEnableOption "rclamonacc real-time ClamAV scanner";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/rclamonacc {
        maintainers = (import ../lib { inherit pkgs; }).maintainers;
      };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/rclamonacc { }";
      description = "The rclamonacc package to use.";
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = (pkgs.formats.json { }).type;
        options = {
          socketPath = lib.mkOption {
            type = lib.types.str;
            default = "/run/clamav/clamd.ctl";
            description = "Path to the ClamAV daemon socket.";
          };
          pidPath = lib.mkOption {
            type = lib.types.str;
            default = "/run/clamav/clamd.pid";
            description = "Path to the ClamAV daemon PID file.";
          };
          maxConnection = lib.mkOption {
            type = lib.types.ints.positive;
            default = 20;
            description = "Maximum number of connections to the ClamAV daemon.";
          };
          directories = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "List of directories to monitor in real-time.";
          };
          excludeDirectories = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "List of directories to exclude from real-time scanning.";
          };
          denyOnError = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Whether to deny file access when scanning fails or errors.";
          };
          excludeUids = lib.mkOption {
            type = lib.types.listOf lib.types.ints.unsigned;
            default = [ ];
            description = "List of UIDs to exclude from scanning.";
          };
          timeoutMs = lib.mkOption {
            type = lib.types.ints.positive;
            default = 5000;
            description = "Timeout in milliseconds for ClamAV scans.";
          };
        };
      };
      default = { };
      description = "Settings for rclamonacc.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.services.clamav.daemon.enable;
        message = "rclamonacc requires services.clamav.daemon.enable to be enabled.";
      }
    ];

    systemd.services.rclamonacc = {
      description = "rclamonacc real-time ClamAV scanner";
      wantedBy = [ "multi-user.target" ];
      after = [ "clamav-daemon.service" ];
      requires = [ "clamav-daemon.service" ];
      serviceConfig = {
        ExecStart = "${pkgs.coreutils}/bin/stdbuf -oL ${rclamonacc-pkg}/bin/rclamonacc ${configFile}";
        Type = "simple";
        Restart = "always";
        RestartSec = "5s";

        # Must run as root in the host namespace to receive fanotify events from the host
        CapabilityBoundingSet = [
          "CAP_SYS_ADMIN"
          "CAP_DAC_OVERRIDE"
          "CAP_DAC_READ_SEARCH"
        ];
        NoNewPrivileges = true;

        # Sandboxing / Security hardening (namespace-safe options only)
        RestrictAddressFamilies = [ "AF_UNIX" ];
        RestrictRealtime = true;
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
      };
    };
  };
}
