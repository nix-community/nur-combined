{
  config,
  lib,
  pkgs,
  utils,
  ...
}:

let
  cfg = config.programs.crossdesk;
  udpPortRange = "${toString cfg.udpPortRange.from}-${toString cfg.udpPortRange.to}";
in
{
  options.programs.crossdesk = {
    enable = lib.mkEnableOption "CrossDesk remote desktop";

    package = lib.mkPackageOption pkgs "crossdesk" { };

    autoStart = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to start CrossDesk on graphical login. Prefer this over the
        autostart setting in CrossDesk, which writes the current store path
        into ~/.config/autostart and breaks after the next update.
      '';
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to open the ports for direct IP connections on every
        interface: TCP {option}`programs.crossdesk.directPort` and UDP
        {option}`programs.crossdesk.udpPortRange`. Leave this off to open them
        only on selected interfaces.
      '';
    };

    directPort = lib.mkOption {
      type = lib.types.port;
      default = 52888;
      description = ''
        TCP port opened for direct IP connections. It must match the port shown
        in CrossDesk, which picks and saves another port when 52888 is taken.
      '';
    };

    udpPortRange = {
      from = lib.mkOption {
        type = lib.types.port;
        default = 47570;
        description = ''
          First UDP port used for direct IP connections. The range is passed to
          CrossDesk as `MINIRTC_DIRECT_UDP_PORT_RANGE`; CrossDesk otherwise
          picks random UDP ports.
        '';
      };
      to = lib.mkOption {
        type = lib.types.port;
        default = 47601;
        description = "Last UDP port used for direct IP connections.";
      };
    };

    uinput.users = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "alice" ];
      description = ''
        Users allowed to write /dev/uinput, which native touch input on X11
        requires. These users can inject arbitrary input events system-wide.
      '';
    };

    headless = {
      enable = lib.mkEnableOption "a CrossDesk virtual desktop on Xvfb as a systemd user service";

      user = lib.mkOption {
        type = lib.types.str;
        example = "alice";
        description = ''
          User that runs the virtual desktop. Lingering is enabled for this user
          so the service starts at boot without a login.
        '';
      };

      size = lib.mkOption {
        type = lib.types.strMatching "[0-9]+x[0-9]+";
        default = "1920x1080";
        description = ''
          Resolution of the virtual display. Width and height must be even and
          between 320 and 8192.
        '';
      };

      session = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "startxfce4";
        description = ''
          Desktop session executable started on the virtual display through
          dbus-run-session, looked up in the system and user profiles. With
          `null` the display shows only CrossDesk.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        environment.sessionVariables.MINIRTC_DIRECT_UDP_PORT_RANGE = udpPortRange;
        environment.systemPackages = [
          cfg.package
        ]
        ++ lib.optional cfg.autoStart (
          pkgs.makeAutostartItem {
            name = "crossdesk";
            inherit (cfg) package;
            appendExtraArgs = [ "--autostart" ];
          }
        );
      }

      # systemd starts the autostart entry as app-crossdesk@autostart.service,
      # whose environment comes from the user manager. Session variables reach
      # it only when a login session imports them, not in a lingering session.
      (lib.mkIf cfg.autoStart {
        systemd.user.services."app-crossdesk@autostart" = {
          overrideStrategy = "asDropin";
          enableDefaultPath = false;
          environment.MINIRTC_DIRECT_UDP_PORT_RANGE = udpPortRange;
        };
      })

      (lib.mkIf cfg.openFirewall {
        networking.firewall = {
          allowedTCPPorts = [ cfg.directPort ];
          allowedUDPPortRanges = [ cfg.udpPortRange ];
        };
      })

      (lib.mkIf (cfg.uinput.users != [ ]) {
        hardware.uinput.enable = true;
        users.groups.uinput.members = cfg.uinput.users;
      })

      (lib.mkIf cfg.headless.enable {
        users.users.${cfg.headless.user}.linger = true;

        systemd.user.services.crossdesk-headless = {
          description = "CrossDesk virtual desktop";
          wantedBy = [ "default.target" ];
          unitConfig.ConditionUser = cfg.headless.user;
          # CrossDesk looks up Xvfb, dbus-run-session and the session in PATH
          path = [
            pkgs.xvfb
            pkgs.dbus
            "/run/wrappers"
            "/etc/profiles/per-user/%u"
            "/run/current-system/sw"
          ];
          environment.MINIRTC_DIRECT_UDP_PORT_RANGE = udpPortRange;
          serviceConfig = {
            ExecStart = utils.escapeSystemdExecArgs [
              (lib.getExe cfg.package)
              "--headless-size"
              cfg.headless.size
              "--headless-session"
              (if cfg.headless.session == null then "none" else cfg.headless.session)
            ];
            Restart = "on-failure";
            RestartSec = 5;
            KillMode = "mixed";
            TimeoutStopSec = 15;
          };
        };
      })
    ]
  );
}
