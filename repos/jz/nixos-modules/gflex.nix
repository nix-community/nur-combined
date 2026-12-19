{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.gflex;
in
{
  options.services.gflex = {
    enable = lib.mkEnableOption "gflex CLI and udev rules for Werewolf VFLEX USB-C PD adapters";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/gflex { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/gflex { }";
      description = "The gflex package to install and register udev rules from.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
    services.udev.packages = [ cfg.package ];
  };
}
