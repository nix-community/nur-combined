# Cheip OS touchscreen desktop environment.
# Registers the "Cheip OS" Wayland session (DRM/KMS shell + Smithay Wayland
# compositor + built-in Rust/Slint touch apps + WebKitGTK browser + XDG file
# chooser portal) with any NixOS display manager (SDDM, GDM, LightDM, greetd,
# cutefish-dm) or directly from a TTY via `cheip-session`.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.desktopManager.cheip;
  defaultPackage =
    if pkgs ? cheip-shell then
      pkgs.cheip-shell
    else
      pkgs.callPackage ../by-name/ch/cheip-shell/package.nix { };

  sessionEnvLines =
    lib.optional (
      cfg.scaleFactor != null
    ) "export SLINT_SCALE_FACTOR=${lib.escapeShellArg (toString cfg.scaleFactor)}"
    ++ lib.optional (
      cfg.rotation != null
    ) "export SLINT_KMS_ROTATION=${lib.escapeShellArg (toString cfg.rotation)}"
    ++ [ "export CHEIP_RENDERER_MODE=${lib.escapeShellArg cfg.renderer}" ]
    ++ lib.mapAttrsToList (k: v: "export ${k}=${lib.escapeShellArg v}") cfg.extraEnv;
in
{
  options.services.desktopManager.cheip = {
    enable = lib.mkEnableOption "Cheip OS touchscreen desktop environment (https://cheipstudio-cmyk.github.io/cheip-os/)";

    package = lib.mkOption {
      type = lib.types.package;
      default = defaultPackage;
      defaultText = lib.literalExpression "pkgs.cheip-shell";
      description = "The Cheip OS shell package to use.";
    };

    scaleFactor = lib.mkOption {
      type = lib.types.nullOr lib.types.number;
      default = null;
      example = 1.5;
      description = ''
        Logical UI scale factor passed as `SLINT_SCALE_FACTOR`.
        When `null`, `cheip-session` automatically computes a touch-friendly
        scale from the active DRM display mode (selecting Cheip OS's two-pane
        tablet layout on tablets/2-in-1s and portrait phone scaling on mobile
        DSI panels).
      '';
    };

    rotation = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          0
          90
          180
          270
        ]
      );
      default = null;
      example = 90;
      description = ''
        Fixed display rotation in degrees passed as `SLINT_KMS_ROTATION`.
        Leave `null` to use the panel's native orientation (and automatic
        accelerometer rotation via `iio-sensor-proxy` when available).
      '';
    };

    renderer = lib.mkOption {
      type = lib.types.enum [
        "auto"
        "femtovg"
        "software"
      ];
      default = "auto";
      description = ''
        LinuxKMS renderer selection: `auto` uses FemtoVG (GLES/EGL) when a GPU
        render node is available and falls back to `software` after repeated
        startup failures; `femtovg` or `software` forces that renderer.
      '';
    };

    extraEnv = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = {
        CHEIP_WL_DEBUG = "1";
      };
      description = "Extra environment variables exported by `cheip-session`.";
    };
  };

  config = lib.mkIf cfg.enable {
    warnings = lib.optional (!config.services.displayManager.enable) ''
      services.desktopManager.cheip.enable registers the Cheip OS Wayland session.
      Enable a display manager (such as services.displayManager.sddm.enable,
      services.displayManager.gdm.enable, or services.greetd.enable) or run
      `cheip-session` directly from a Linux virtual console.
    '';

    services.displayManager.sessionPackages = [ cfg.package ];
    services.displayManager.defaultSession = lib.mkDefault "cheip";

    environment.etc."cheip/session.env".text = lib.concatStringsSep "\n" sessionEnvLines + "\n";

    environment.systemPackages = [
      cfg.package
      pkgs.adwaita-icon-theme
      pkgs.shared-mime-info
      pkgs.xkeyboard-config
      pkgs.xdg-user-dirs
      pkgs.xdg-utils
    ];

    environment.pathsToLink = [
      "/share/cheip"
      "/share/polkit-1"
      "/share/wayland-sessions"
      "/share/xdg-desktop-portal"
      "/share/X11/xkb"
    ];

    services.graphical-desktop.enable = true;
    hardware.graphics.enable = lib.mkDefault true;
    hardware.sensor.iio.enable = lib.mkDefault true;
    xdg.icons.enable = true;

    services.udev.packages = [ cfg.package ];
    services.dbus.packages = [ cfg.package ];

    security.polkit.enable = true;
    security.polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (!subject.isInGroup("wheel")) {
          return;
        }
        if (action.id == "net.hadess.SensorProxy.claim-sensor" ||
            action.id.indexOf("org.freedesktop.NetworkManager.") == 0 ||
            action.id.indexOf("org.freedesktop.ModemManager1.") == 0) {
          return polkit.Result.YES;
        }
      });
    '';

    # Match the graphical-session.target lifecycle so xdg-desktop-portal and
    # user services activate cleanly once cheip-shell exports WAYLAND_DISPLAY.
    systemd.user.targets.graphical-session = {
      description = "Cheip OS graphical session";
      documentation = [ "man:systemd.special(7)" ];
    };

    systemd.user.services.cheip-graphical-session = {
      description = "Activate the Cheip OS graphical session target";
      wants = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${pkgs.coreutils}/bin/true";
        RemainAfterExit = true;
      };
    };

    networking.networkmanager.enable = lib.mkDefault true;
    hardware.bluetooth.enable = lib.mkDefault true;
    services.upower.enable = lib.mkDefault true;
    services.power-profiles-daemon.enable = lib.mkDefault true;
    services.gnome.gnome-keyring.enable = lib.mkDefault true;

    services.pipewire = {
      enable = lib.mkDefault true;
      alsa.enable = lib.mkDefault true;
      pulse.enable = lib.mkDefault true;
      wireplumber.enable = lib.mkDefault true;
    };

    boot.plymouth = lib.mkIf config.boot.plymouth.enable {
      themePackages = lib.mkAfter [ cfg.package ];
      theme = lib.mkDefault "cheip";
    };

    fonts.packages = [
      pkgs.noto-fonts
      pkgs.noto-fonts-color-emoji
      pkgs.dejavu_fonts
    ];

    xdg.portal = {
      enable = true;
      extraPortals = [
        cfg.package
        pkgs.xdg-desktop-portal-gtk
      ];
      configPackages = lib.mkDefault [ cfg.package ];
    };
  };
}
