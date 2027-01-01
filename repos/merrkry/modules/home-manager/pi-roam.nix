{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.pi-roam;
in
{
  _class = "homeManager";

  options.services.pi-roam = {
    enable = lib.mkEnableOption "the Pi Roam server";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../../pkgs/pi-roam.nix { };
      defaultText = lib.literalExpression "nur.repos.merrkry.pi-roam";
      description = "Pi Roam package to use.";
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "--port"
        "8800"
      ];
      description = "Arguments passed to `pi-roam server`.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    systemd.user.services.pi-roam = {
      Unit.Description = "Pi Roam server";
      Install.WantedBy = [ "default.target" ];

      Service = {
        ExecStart = lib.hm.strings.escapeSystemdExecArgs (
          [
            (lib.getExe cfg.package)
            "server"
          ]
          ++ cfg.extraArgs
        );
        Restart = "on-failure";
        KillMode = "mixed";

        # The foreground server prints a sign-in link on stdout.
        StandardOutput = "null";
        StandardError = "journal";
      };
    };
  };
}
