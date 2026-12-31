# Keymap, font and shells of the image's consoles.
{
  config,
  lib,
  options,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.boot.alpineRecovery;

  hostXkb = config.services.xserver.xkb;
  # The layout has a default even on hosts without X.
  hostSetsLayout =
    options.services.xserver.xkb.layout.highestPrio < (lib.mkOptionDefault null).priority;
  mkXkbOption =
    name:
    mkOption {
      type = types.str;
      default = hostXkb.${name};
      defaultText = lib.literalExpression "config.services.xserver.xkb.${name}";
      description = ''
        As in {option}`services.xserver.xkb.${name}`. It is only used if
        {option}`boot.alpineRecovery.xkb.layout` is not `null`.
      '';
    };
in
{
  options.boot.alpineRecovery = {
    keymap = mkOption {
      type = types.either types.str types.path;
      default = config.console.keyMap;
      defaultText = lib.literalExpression "config.console.keyMap";
      description = "Keymap of the consoles, as in {option}`console.keyMap`.";
    };
    xkb = {
      layout = mkOption {
        type = types.nullOr types.str;
        default = if hostSetsLayout then hostXkb.layout else null;
        defaultText = lib.literalMD "{option}`services.xserver.xkb.layout`, if the host sets it";
        example = "de";
        description = ''
          Keyboard layout in X, for `gparted-up`. With `null`, it follows
          {option}`boot.alpineRecovery.keymap`, which only works for keymaps
          that systemd knows, not for files.
        '';
      };
      model = mkXkbOption "model";
      variant = mkXkbOption "variant";
      options = mkXkbOption "options";
      extraLayouts = mkOption {
        inherit (options.services.xserver.xkb.extraLayouts) type;
        default = hostXkb.extraLayouts;
        defaultText = lib.literalExpression "config.services.xserver.xkb.extraLayouts";
        example = lib.literalExpression ''
          {
            mine = {
              description = "My layout";
              languages = [ "eng" ];
              symbolsFile = ./mine;
            };
          }
        '';
        description = ''
          Layouts to add to Alpine's, as in
          {option}`services.xserver.xkb.extraLayouts`. Only `symbolsFile` is
          used. The other files, such as `typesFile`, are ignored.
        '';
      };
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
