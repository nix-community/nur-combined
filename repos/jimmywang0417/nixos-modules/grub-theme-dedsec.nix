{
  config,
  lib,
  pkgs,
  ...
}:
let
  variants = import ../pkgs/grub-theme-dedsec/variants.nix;
  cfg = config.boot.loader.grub.dedsecTheme;
in
{
  options.boot.loader.grub.dedsecTheme =
    lib.mapAttrs (
      _:
      {
        default,
        description,
        values,
      }:
      lib.mkOption {
        inherit default description;
        type = lib.types.enum values;
      }
    ) variants
    // {
      enable = lib.mkEnableOption "the DedSec GRUB theme";
    };

  config = lib.mkIf cfg.enable {
    boot.loader.grub.theme = pkgs.callPackage ../pkgs/grub-theme-dedsec (
      builtins.intersectAttrs variants cfg
    );
  };
}
