{ config, lib, pkgs, ... }:
{
  # Shared with whiterun (secondary upsmon) and HA (read-only user).
  sops.secrets.nut-upsmon-primary-password = {
    sopsFile = ../../../secrets/nut.yaml;
    key = "upsmon_primary_password";
  };
  sops.secrets.nut-whiterun-password = {
    sopsFile = ../../../secrets/nut.yaml;
    key = "whiterun_secondary_password";
  };
  sops.secrets.nut-ha-password = {
    sopsFile = ../../../secrets/nut.yaml;
    key = "homeassistant_password";
  };

  power.ups = {
    enable = true;
    mode = "netserver";

    ups.itaipu2 = {
      driver = "sms_ser";
      port = "/dev/serial/by-id/usb-Prolific_Technology_Inc._USB-Serial_Controller_DKCRb11CN11-if00-port0";
    };

    users = {
      # Local upsmon (primary on the machine that owns the driver).
      upsmon = {
        passwordFile = config.sops.secrets.nut-upsmon-primary-password.path;
        upsmon = "primary";
      };
      # Whiterun's upsmon connects from the network as secondary.
      whiterun = {
        passwordFile = config.sops.secrets.nut-whiterun-password.path;
        upsmon = "secondary";
      };
      # Read-only: no actions/instcmds. NUT allows anonymous reads, but HA
      # gets its own credential instead of sharing upsmon's.
      homeassistant = {
        passwordFile = config.sops.secrets.nut-ha-password.path;
      };
    };

    upsmon.monitor.itaipu2 = {
      user = "upsmon";
      type = "primary";
    };

    # nixpkgs leaves upsd.conf without LISTEN lines, so NUT only binds
    # loopback. HA is local; whiterun reaches this over Tailscale, which is
    # already a trusted firewall interface.
    upsd.listen = [
      {
        address = "0.0.0.0";
      }
    ];
  };

  # nixpkgs starts upsd before the driver and does not restart it when
  # ups.conf changes, so it keeps the old socket path.
  #
  # nixpkgs also models upsdrv as a oneshot: if sms_ser fails at boot
  # (e.g. udev has not created the usb-serial by-id symlink yet, or the
  # UPS is disconnected), the unit stays failed and never retries. Track
  # the driver as the main process and retry forever instead, like NUT's
  # own nut-driver@.service does.
  systemd.services.upsdrv = {
    after = lib.mkForce [ "local-fs.target" ];
    before = [ "upsd.service" ];
    unitConfig.StartLimitIntervalSec = 0;
    serviceConfig = {
      Type = lib.mkForce "forking";
      RemainAfterExit = lib.mkForce false;
      PIDFile = "/var/lib/nut/sms_ser-itaipu2.pid";
      Restart = "always";
      RestartSec = "15s";
      # A crash or unclean shutdown can leave a stale PID file behind
      # (and the old PID can be reused on the next boot).
      ExecStartPre = lib.mkForce (
        "${pkgs.coreutils}/bin/rm -f "
        + "/var/lib/nut/sms_ser-itaipu2.pid /var/lib/nut/sms_ser-itaipu2"
      );
      ExecStop = lib.mkForce "-${config.power.ups.package}/bin/upsdrvctl -u root stop itaipu2";
    };
  };
  systemd.services.upsd = {
    after = [ "upsdrv.service" ];
    restartTriggers = [ config.environment.etc."nut/ups.conf".source ];
  };
}
