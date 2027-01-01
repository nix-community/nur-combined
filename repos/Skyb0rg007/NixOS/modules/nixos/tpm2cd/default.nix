{ packagesFor }:
{
  config,
  lib,
  pkgs,
  utils,
  ...
}:
let
  cfg = config.services.tpm2cd;

  skyenet = packagesFor pkgs;

  # Only visible inside the private network namespace.
  port = 35963;

  socketPath = "/run/tpm2cd/pcscd.comm";

  slots = lib.filterAttrs (_: path: path != null) cfg.keys;

  readerConfig = pkgs.writeTextDir "vpcd.conf" ''
    FRIENDLYNAME "Virtual PCD"
    DEVICENAME   /dev/null:${toString port}
    LIBPATH      ${cfg.vpcdPackage}/var/lib/pcsc/drivers/serial/libifdvpcd.so
    CHANNELID    ${toString port}
  '';

  pcscdCommand = utils.escapeSystemdExecArgs [
    (lib.getExe' cfg.pcscdPackage "pcscd")
    "--foreground"
    "--disable-polkit"
    "--config"
    readerConfig
  ];

  # Watches the socket table rather than connecting, since vpcd would take a
  # connection for a card.
  waitForSocket =
    name: filter:
    pkgs.writeShellScript "tpm2cd-wait-${name}" ''
      until [ -n "$(${lib.getExe' pkgs.iproute2 "ss"} -H -t -n -4 ${filter})" ]; do
        ${lib.getExe' pkgs.coreutils "sleep"} 0.1
      done
    '';

  scdaemonWrapper = pkgs.writeShellScriptBin "tpm2cd-scdaemon" ''
    export PCSCLITE_CSOCK_NAME=${socketPath}
    exec ${cfg.gnupgPackage}/libexec/scdaemon "$@"
  '';
in
{
  options.services.tpm2cd = {
    enable = lib.mkEnableOption "" // {
      description = ''
        Whether to enable tpm2cd, which presents TPM-backed OpenPGP subkeys
        to GnuPG as a smart card.

        The keys have to be provisioned with {command}`tpm2sh` first, see
        {manpage}`tpm2cd(1)`. The card is served through a private
        {command}`pcscd`, separate from {option}`services.pcscd`, which only
        {option}`services.tpm2cd.user` can reach. To use it, that user points
        GnuPG at the {command}`tpm2cd-scdaemon` wrapper, preferably in a
        dedicated `GNUPGHOME`:

        `gpg-agent.conf`:
        ```
        scdaemon-program /run/current-system/sw/bin/tpm2cd-scdaemon
        ```

        `scdaemon.conf`:
        ```
        disable-ccid
        pcsc-shared
        reader-port Virtual PCD 00 00
        ```
      '';
    };

    package = lib.mkPackageOption skyenet "tpm2sh" { pkgsText = "skyenet"; };

    pcscdPackage = lib.mkPackageOption pkgs "pcsclite" { };

    vpcdPackage = lib.mkPackageOption pkgs "vsmartcard-vpcd" { };

    gnupgPackage = lib.mkOption {
      type = lib.types.package;
      default = config.programs.gnupg.package;
      defaultText = lib.literalExpression "config.programs.gnupg.package";
      description = "The GnuPG package whose {command}`scdaemon` the {command}`tpm2cd-scdaemon` wrapper runs.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      example = "alice";
      description = "The user who may access the card.";
    };

    certificate = lib.mkOption {
      type = lib.types.path;
      example = lib.literalExpression "./card.pgp";
      description = ''
        The public OpenPGP certificate the keys belong to, as written by
        {command}`gpg --export`.
      '';
    };

    keys =
      lib.genAttrs
        [
          "sign"
          "encrypt"
          "auth"
        ]
        (
          slot:
          lib.mkOption {
            type = lib.types.nullOr lib.types.externalPath;
            default = null;
            example = "/etc/tpm2cd/${slot}.tpm";
            description = ''
              Loadable TPMKey file for the card's `${slot}` slot, as written by
              {command}`tpm2sh import --loadable --lock`. It is read by the
              service manager, so it can be readable by root only.
            '';
          }
        );

    parentAuth = {
      command = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "/run/current-system/sw/bin/cat /run/secrets/tpm-parent";
        description = ''
          Command that prints the password of the storage parent. It runs as
          the `tpm2cd` user, without a shell or network access. When `null`,
          the parent has an empty password.
        '';
      };

      format = lib.mkOption {
        type = lib.types.enum [
          "text"
          "hex"
        ];
        default = "text";
        description = "How to interpret the output of {option}`services.tpm2cd.parentAuth.command`.";
      };
    };

    device = lib.mkOption {
      type = lib.types.path;
      default = "/dev/tpmrm0";
      description = "The TPM device to use.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = slots != { };
        message = "services.tpm2cd.keys: at least one of sign, encrypt or auth must be set.";
      }
      {
        assertion = config.security.tpm2.tssGroup != null;
        message = "services.tpm2cd accesses the TPM through security.tpm2.tssGroup, which must not be null.";
      }
    ];

    environment.systemPackages = [
      cfg.package
      scdaemonWrapper
    ];

    security.tpm2.enable = true;

    users.users.tpm2cd = {
      isSystemUser = true;
      group = "tpm2cd";
    };
    users.groups.tpm2cd = { };

    systemd.sockets.tpm2cd-pcscd = {
      description = "Private PC/SC socket for the TPM OpenPGP card";
      partOf = [ "tpm2cd.service" ];
      unitConfig.StopWhenUnneeded = true;
      socketConfig = {
        ListenStream = socketPath;
        SocketUser = cfg.user;
        SocketMode = "0600";
        RemoveOnStop = true;
      };
    };

    systemd.services.tpm2cd-pcscd = {
      description = "Private PC/SC reader for the TPM OpenPGP card";
      bindsTo = [ "tpm2cd-pcscd.socket" ];
      after = [ "tpm2cd-pcscd.socket" ];
      partOf = [ "tpm2cd.service" ];
      unitConfig.StopWhenUnneeded = true;
      serviceConfig = {
        Type = "exec";
        ExecStart = pcscdCommand;
        DynamicUser = true;
        # vpcd listens on all interfaces, and PINs and decrypted data cross
        # that connection in cleartext.
        PrivateNetwork = true;
        # pcscd keeps its pid file in /run/pcscd, which would otherwise clash
        # with the host's.
        RuntimeDirectory = "tpm2cd-pcscd";
        BindPaths = [ "/run/tpm2cd-pcscd:/run/pcscd" ];
        PrivateDevices = true;
        ProtectHome = true;
        TimeoutStopSec = "10s";
      };
    };

    systemd.services.tpm2cd = {
      description = "TPM OpenPGP card";
      wantedBy = [ "multi-user.target" ];
      bindsTo = [ "tpm2cd-pcscd.service" ];
      after = [
        "tpm2cd-pcscd.service"
        "tpm2.target"
      ];
      unitConfig.JoinsNamespaceOf = "tpm2cd-pcscd.service";
      # A changed pcscd takes this service down with it. Being restarted
      # itself is what brings both back up.
      restartTriggers = [
        pcscdCommand
        cfg.user
      ];
      environment.GNUPGHOME = "/run/tpm2cd-gnupg";
      serviceConfig = {
        Type = "exec";
        ExecStartPre = waitForSocket "listener" "-l 'sport = :${toString port}'";
        ExecStart = lib.concatStringsSep " " (
          [
            (utils.escapeSystemdExecArgs [
              (lib.getExe' cfg.package "tpm2cd")
              "--device"
              cfg.device
              "--openpgp"
              cfg.certificate
            ])
          ]
          ++ lib.mapAttrsToList (slot: _: "--${slot} %d/${slot}.tpm") slots
          ++ lib.optional (cfg.parentAuth.command != null) (
            utils.escapeSystemdExecArgs [
              "--parent-auth-cmd"
              cfg.parentAuth.command
              "--parent-auth-format"
              cfg.parentAuth.format
            ]
          )
        );
        ExecStartPost = waitForSocket "card" "state established 'dport = :${toString port}'";
        LoadCredential = lib.mapAttrsToList (slot: path: "${slot}.tpm:${path}") slots;
        User = "tpm2cd";
        Group = "tpm2cd";
        SupplementaryGroups = [ config.security.tpm2.tssGroup ];
        RuntimeDirectory = "tpm2cd-gnupg";
        RuntimeDirectoryMode = "0700";
        PrivateNetwork = true;
        DevicePolicy = "closed";
        DeviceAllow = [ "${cfg.device} rw" ];
        CapabilityBoundingSet = "";
        LockPersonality = true;
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectClock = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectSystem = "strict";
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_NETLINK"
          "AF_UNIX"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        TimeoutStartSec = "15s";
        TimeoutStopSec = "10s";
      };
    };
  };
}
