# Keymap, font and shells of the image's consoles.
{
  config,
  lib,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.boot.alpineRecovery;
in
{
  options.boot.alpineRecovery = {
    keymap = mkOption {
      type = types.either types.str types.path;
      default = config.console.keyMap;
      defaultText = lib.literalExpression "config.console.keyMap";
      description = "Keymap of the consoles, as in {option}`console.keyMap`.";
    };
    font = mkOption {
      type = types.nullOr (types.either types.str types.path);
      default = config.console.font;
      defaultText = lib.literalExpression "config.console.font";
      description = ''
        Font of the consoles, as in {option}`console.font`. It must be a PSF
        font. With `null`, the kernel's own font is used.
      '';
    };
    consoles = mkOption {
      type = types.nonEmptyListOf types.str;
      default = [
        "tty1"
        "tty2"
        "tty3"
      ];
      example = [
        "tty1"
        "ttyS0"
      ];
      description = "Terminals to start a shell on.";
    };
    helpText = mkOption {
      type = types.lines;
      default = import ../../pkgs/alpine-recovery/help.nix {
        inherit lib;
        wifi = cfg.wifi.enable;
      };
      defaultText = lib.literalMD "a summary of the commands in the image";
      example = lib.literalExpression ''
        options.boot.alpineRecovery.helpText.default + "\n  Backups are on the NAS.\n"
      '';
      description = ''
        Text to show when a shell starts on a console. Setting this replaces the
        default. To add to it instead, start from the default, as in the example.
      '';
    };
  };
}
