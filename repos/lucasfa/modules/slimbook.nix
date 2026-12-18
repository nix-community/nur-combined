{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.hardware.slimbook;
  nurPkgs = import ../default.nix { inherit pkgs; };
in
{
  options.hardware.slimbook = {
    enable = lib.mkEnableOption ''
      Slimbook laptop support: slimbookctl, and saving/restoring the
      laptop settings (keyboard backlight, profiles...) across reboots
      and suspend.

      On AMD models, also consider `hardware.cpu.amd.ryzen-smu.enable`,
      which libslimbook uses to read the TDP'';

    qc71.enable = lib.mkEnableOption ''
      the qc71_laptop kernel module with Slimbook's patches, for
      QC71-based models (Titan, Evo, Executive, Hero, ProX...).
      Essential and other Clevo-based models use clevo_platform instead'';

    service.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to run slimbook-service, which reacts to hotkeys and
        touchpad toggles and feeds the "Slimbook Service" tray indicator
        (run `slimbookindicator` in the session; it can add itself to
        autostart from its preferences).
      '';
    };

    controlpanel.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to install Slimbook Control Panel and its root helper,
        which is started on demand over D-Bus.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = nurPkgs.libslimbook;
      defaultText = lib.literalExpression "nur.libslimbook";
      description = "The libslimbook package (provides slimbookctl).";
    };
    service.package = lib.mkOption {
      type = lib.types.package;
      default = nurPkgs.slimbook-service;
      defaultText = lib.literalExpression "nur.slimbook-service";
      description = "The slimbook-service package.";
    };
    controlpanel.package = lib.mkOption {
      type = lib.types.package;
      default = nurPkgs.slimbook-controlpanel;
      defaultText = lib.literalExpression "nur.slimbook-controlpanel";
      description = "The slimbook-controlpanel package.";
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        environment.systemPackages = [ cfg.package ];

        # The udev rule starts slimbook-settings.service (config-load, and
        # config-store when stopped) once qc71_laptop or clevo_platform loads
        services.udev.packages = [ cfg.package ];
        systemd.packages = [ cfg.package ];
        environment.etc."systemd/system-sleep/slimbook-sleep".source =
          "${cfg.package}/lib/systemd/system-sleep/slimbook-sleep";
      }

      (lib.mkIf cfg.qc71.enable {
        boot.extraModulePackages = [
          (config.boot.kernelPackages.callPackage ../pkgs/linux-packages/qc71_slimbook_laptop.nix { })
        ];
        boot.kernelModules = [ "qc71_laptop" ];
      })

      (lib.mkIf cfg.service.enable {
        environment.systemPackages = [ cfg.service.package ];
        systemd.packages = [ cfg.service.package ];
        systemd.services.slimbook-service.wantedBy = [ "multi-user.target" ];
      })

      (lib.mkIf cfg.controlpanel.enable {
        environment.systemPackages = [ cfg.controlpanel.package ];
        services.dbus.packages = [ cfg.controlpanel.package ];
      })
    ]
  );
}
