# ABNT2 Extended keyboard layout for graphical sessions and the consoles.
{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.i18n.abnt2ext;

  abnt2ext = pkgs.callPackage ../../pkgs/abnt2ext { };
in
{
  options.i18n.abnt2ext = {
    enable = lib.mkEnableOption "the ABNT2 Extended keyboard layout";

    defaultLayout = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to use ABNT2 Extended as the default keyboard layout. An
        explicit {option}`services.xserver.xkb.layout` takes precedence.
      '';
    };

    capsLockAsControl = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether Caps Lock acts as Control, on the virtual consoles and, with
        {option}`i18n.abnt2ext.defaultLayout`, in graphical sessions.

        In the latter case this defines {option}`services.xserver.xkb.options`,
        which replaces its default, `terminate:ctrl_alt_bksp`. To keep
        Ctrl+Alt+Backspace, add that value to the option yourself.
      '';
    };

    console.enable = lib.mkOption {
      type = lib.types.bool;
      default = cfg.defaultLayout;
      defaultText = lib.literalExpression "config.i18n.abnt2ext.defaultLayout";
      description = ''
        Whether to use ABNT2 Extended on the virtual consoles. An explicit
        {option}`console.keyMap` takes precedence.
      '';
    };

    keymap = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      default = pkgs.callPackage ../../pkgs/abnt2ext/keymap.nix {
        inherit abnt2ext;
        xkbOptions = lib.optional cfg.capsLockAsControl "caps:ctrl_modifier";
      };
      defaultText = lib.literalMD "keymap compiled from the `abnt2ext` symbols file";
      description = ''
        Complete XKB keymap file, for programs that cannot load a layout by its
        name. It is only built if something uses it.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.xserver.xkb = {
      extraLayouts.abnt2ext = {
        description = "ABNT2 extended keyboard";
        languages = [ "por" ];
        symbolsFile = "${abnt2ext}/share/X11/xkb/symbols/abnt2ext";
      };
      layout = lib.mkIf cfg.defaultLayout (lib.mkDefault "abnt2ext");
      options = lib.mkIf (cfg.defaultLayout && cfg.capsLockAsControl) "caps:ctrl_modifier";
    };

    console.keyMap = lib.mkIf cfg.console.enable (
      lib.mkDefault "${abnt2ext}/share/keymaps/i386/qwerty/abnt2ext${lib.optionalString cfg.capsLockAsControl "-caps-ctrl"}.map"
    );
  };
}
