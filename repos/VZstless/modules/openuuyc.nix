{ config, lib, pkgs, ... }:

let
  cfg = config.services.openuuyc;
in
{
  options.services.openuuyc = {
    enable = lib.mkEnableOption "OpenUUYC remote desktop client";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.openuuyc-unstable or (pkgs.callPackage ../pkgs/by-name/op/openuuyc-unstable/package.nix { });
      defaultText = lib.literalExpression "pkgs.openuuyc-unstable";
      description = "The OpenUUYC package to use.";
    };

    vkms.enable = lib.mkEnableOption "the OpenUUYC VKMS helper for virtual displays";
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    fonts.packages = [ pkgs.noto-fonts-cjk-sans ];

    boot.kernelModules = [ "uinput" ];

    services.udev.extraRules = ''
      KERNEL=="uinput", SUBSYSTEM=="misc", TAG+="uaccess", OPTIONS+="static_node=uinput"
    '';

    systemd.user.services.app-openuuyc = {
      description = "OpenUUYC remote control host";

      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" "xdg-desktop-portal.service" ];

      startLimitIntervalSec = 500;
      startLimitBurst = 5;

      unitConfig.ConditionFileIsExecutable = "${cfg.package}/bin/OpenUUYC";

      serviceConfig = {
        Type = "simple";
        ExecStart = "${cfg.package}/bin/OpenUUYC gui --background";
        Restart = "on-failure";
        RestartSec = "5s";
        KillMode = "process";
      };
    };

    systemd.sockets.openuuyc-vkms = lib.mkIf cfg.vkms.enable {
      description = "OpenUUYC virtual display helper socket";

      wantedBy = [ "sockets.target" ];

      startLimitIntervalSec = 10;
      startLimitBurst = 5;

      socketConfig = {
        ListenStream = "/run/openuuyc-vkms/control.sock";
        SocketMode = "0666";
      };
    };

    systemd.services.openuuyc-vkms = lib.mkIf cfg.vkms.enable {
      description = "OpenUUYC virtual display helper";

      requires = [ "openuuyc-vkms.socket" "sys-kernel-config.mount" ];
      after = [ "openuuyc-vkms.socket" "sys-kernel-config.mount" ];

      startLimitIntervalSec = 10;
      startLimitBurst = 5;

      serviceConfig = {
        Type = "simple";
        ExecStart = "${cfg.package}/bin/openuuyc-vkms";
        Restart = "on-failure";

        ProtectSystem = "strict";
        ReadWritePaths = [ "/sys/kernel/config" ];
        ProtectKernelTunables = true;
        PrivateDevices = true;
        ProtectHome = true;
        PrivateTmp = true;
        PrivateNetwork = true;
        IPAddressDeny = [ "any" ];
        ProtectClock = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectControlGroups = true;
        RestrictAddressFamilies = [ "AF_UNIX" ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
        NoNewPrivileges = true;
        CapabilityBoundingSet = [ "CAP_SYS_MODULE" "CAP_SETPCAP" ];
        SystemCallArchitectures = [ "native" ];
        SystemCallFilter = [ "@system-service" "@module" ];
        SystemCallErrorNumber = "EPERM";
        UMask = "0077";
        TasksMax = 64;
        MemoryMax = "64M";
        LimitNOFILE = 256;
      };
    };
  };
}
