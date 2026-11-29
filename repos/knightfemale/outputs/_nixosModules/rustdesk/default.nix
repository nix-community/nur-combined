{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.rustdesk;

  # The root service starts the user `--server` via `current_exe`,
  # bypassing the nixpkgs wrapper.
  # Pass the GStreamer paths through PAM so sudo sessions inherit them.
  gstreamerPluginPath = lib.makeSearchPath "lib/gstreamer-1.0" [
    pkgs.pipewire
    pkgs.gst_all_1.gst-plugins-base
    pkgs.gst_all_1.gstreamer.out
  ];
in
{
  options.programs.rustdesk = {
    enable = lib.mkEnableOption "RustDesk host service";

    package = lib.mkPackageOption pkgs "rustdesk-flutter" { };

    uinput.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to enable uinput for remote keyboard and mouse input.
      '';
    };

    gstreamer.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to add GStreamer plugin paths to the PAM environment for screen capture.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    hardware.uinput.enable = lib.mkIf cfg.uinput.enable true;

    environment.sessionVariables = lib.mkIf cfg.gstreamer.enable {
      GST_PLUGIN_SYSTEM_PATH_1_0 = lib.mkDefault gstreamerPluginPath;
    };

    systemd.services.rustdesk = {
      description = "RustDesk host service";
      requires = [ "network.target" ];
      after = [ "systemd-user-sessions.service" ];
      wantedBy = [ "multi-user.target" ];

      # `--service` calls loginctl, ps, pkill, getent, awk, sh and sudo.
      # Use /run/wrappers for setuid sudo; makeBinPath appends /bin and /sbin.
      path = [
        "/run/wrappers"
      ]
      ++ (with pkgs; [
        bash
        config.systemd.package
        coreutils
        findutils
        gawk
        glibc.getent
        gnugrep
        procps
        which
        xauth
        xrandr
      ]);

      environment = {
        PULSE_LATENCY_MSEC = "60";
        PIPEWIRE_LATENCY = "1024/48000";
      };

      serviceConfig = {
        Type = "simple";
        ExecStart = "${lib.getExe cfg.package} --service";
        ExecStop = "${pkgs.procps}/bin/pkill -f 'rustdesk --'";
        KillMode = "mixed";
        TimeoutStopSec = 30;
        User = "root";
        LimitNOFILE = 100000;
        Restart = "on-failure";
        RestartSec = 5;
        # IPC sockets live in /tmp/rustdesk-service and /tmp/rustdesk-<uid>.
        PrivateTmp = false;
      };
    };
  };

  meta.maintainers = with lib.maintainers; [ knightfemale ];
}
