{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.programs.blueferry;
in
{
  options.programs.blueferry = {
    enable = lib.mkEnableOption "BlueFerry, an iPhone iMessage/SMS/notifications bridge to Linux over Bluetooth";

    package = lib.mkPackageOption pkgs "blueferry" { };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    services.dbus.packages = [ cfg.package ];

    systemd.user.services.blueferry = {
      description = "BlueFerry — iPhone↔Linux Bluetooth bridge";
      documentation = [ "https://github.com/erikwb/blueferry" ];
      wantedBy = [ "default.target" ];

      unitConfig = {
        ConditionPathExists = "%h/.config/blueferry/local.env";
      };

      serviceConfig = {
        Type = "dbus";
        BusName = "io.weirdware.BlueFerry";
        ExecStart = "${cfg.package}/bin/blueferry run";
        Restart = "on-failure";
        # EX_TEMPFAIL: the daemon's own deliberate package-upgrade restart request.
        RestartForceExitStatus = 75;
        RestartSec = 5;
        # Cancels queued jobs, then lets one in-flight Bluetooth operation and
        # its session cleanup finish; incoming transfers have a 120s bound.
        TimeoutStopSec = 180;
        UMask = "0077";
        NoNewPrivileges = true;
        CapabilityBoundingSet = "";
        PrivateDevices = true;
        ProtectClock = true;
        ProtectControlGroups = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectSystem = "strict";
        # Python's D-Bus/GObject bindings may use libffi executable
        # trampolines, so MemoryDenyWriteExecute is intentionally omitted.
        RestrictNamespaces = true;
        SystemCallArchitectures = "native";
        # The backend reaches Bluetooth exclusively through D-Bus
        RestrictAddressFamilies = "AF_UNIX";
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
      };
    };
  };
}
