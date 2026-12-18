{
  config,
  lib,
  options,
  pkgs,
  ...
}:

let
  cfg = config.programs.garlic-transfer;
in
{
  options.programs.garlic-transfer = {
    enable = lib.mkEnableOption "GarlicTransfer, a PS5 save download and upload tool";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/garlic-transfer { };
      defaultText = lib.literalMD "the `garlic-transfer` package from this repository";
      description = "The GarlicTransfer package to install.";
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to open the ports the PS5 connects back to during pairing and
        PC-to-PS5 uploads: TCP 1004–1005 and UDP 1006.
      '';
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        # Also links upstream's polkit action into /run/current-system/sw.
        environment.systemPackages = [ cfg.package ];

        # Pairing and uploads elevate the Python backend with pkexec.
        security.polkit.enable = true;

        networking.firewall = lib.mkIf cfg.openFirewall {
          allowedTCPPorts = [
            1004
            1005
          ];
          allowedUDPPorts = [ 1006 ];
        };
      }

      # Newer NixOS releases install the setuid pkexec wrapper only on request.
      (lib.optionalAttrs (options.security.polkit ? enablePkexecWrapper) {
        security.polkit.enablePkexecWrapper = true;
      })
    ]
  );
}
