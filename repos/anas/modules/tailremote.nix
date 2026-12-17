{
  config,
  lib,
  options,
  pkgs,
  ...
}:

let
  cfg = config.services.tailremote;

  optionalArg =
    flag: value:
    lib.optionals (value != null && value != "") [
      flag
      (toString value)
    ];

  args = lib.concatLists [
    (optionalArg "--port" cfg.port)
    (optionalArg "--https-port" cfg.httpsPort)
    (lib.optional cfg.headless "--headless")
    (lib.optional cfg.direct "--direct")
    (optionalArg "--token" cfg.token)
    cfg.extraArgs
  ];

  execStart = lib.escapeShellArgs (
    [
      "${lib.getExe cfg.package}"
      "up"
    ]
    ++ args
  );

  # NixOS and Home Manager expose incompatible schemas for
  # `systemd.user.services`, just like the other modules in this repository.
  isHomeManager = options.systemd.user.services.type.getSubOptions [ ] ? Unit;
  useHomeManager = cfg.unitStyle == "home-manager" || (cfg.unitStyle == "auto" && isHomeManager);

  serviceUnit =
    if useHomeManager then
      {
        Unit = {
          Description = "TailRemote native host";
          Documentation = [ "https://github.com/LewisOrton/tailremote" ];
          After = [
            "graphical-session.target"
            "pipewire.service"
            "wireplumber.service"
          ];
          PartOf = [ "graphical-session.target" ];
        };

        Service = {
          Type = "simple";
          ExecStart = execStart;
          Restart = "on-failure";
          RestartSec = "3";
          TimeoutStopSec = "5";
          NoNewPrivileges = "yes";
        };

        Install.WantedBy = [ "graphical-session.target" ];
      }
    else
      {
        description = "TailRemote native host";
        documentation = [ "https://github.com/LewisOrton/tailremote" ];

        after = [
          "graphical-session.target"
          "pipewire.service"
          "wireplumber.service"
        ];
        partOf = [ "graphical-session.target" ];
        wantedBy = [ "graphical-session.target" ];

        serviceConfig = {
          Type = "simple";
          ExecStart = execStart;
          Restart = "on-failure";
          RestartSec = "3";
          TimeoutStopSec = "5";
          NoNewPrivileges = "yes";
        };
      };
in
{
  options.services.tailremote = {
    enable = lib.mkEnableOption "TailRemote host";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.tailremote;
      description = "The TailRemote package to use.";
    };

    unitStyle = lib.mkOption {
      type = lib.types.enum [
        "auto"
        "nixos"
        "home-manager"
      ];
      default = "auto";
      description = ''
        The systemd user unit schema to emit. `"auto"` detects whether the
        module is evaluated with NixOS or Home Manager.
      '';
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 7442;
      description = "Local host HTTP port.";
    };

    httpsPort = lib.mkOption {
      type = lib.types.port;
      default = 7443;
      description = "HTTPS port exposed by Tailscale serve.";
    };

    headless = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Start the host in headless mode without the Wayland Hub UI.";
    };

    direct = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Start in Direct Network mode instead of Tailscale mode.";
    };

    token = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Access token for Direct Network mode.";
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "--allow-local" ];
      description = ''
        Extra arguments passed to `tailremote up`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.user.services.tailremote = serviceUnit;
  };
}
