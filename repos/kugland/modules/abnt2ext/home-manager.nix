# ABNT2 Extended keyboard layout for Wayland compositors, including KDE Plasma.
{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.i18n.abnt2ext;

  abnt2ext = pkgs.callPackage ../../pkgs/abnt2ext { };
  inherit (config.wayland.windowManager) hyprland sway;

  xkbOptions = lib.optional cfg.capsLockAsControl "caps:ctrl_modifier" ++ cfg.xkbOptions;

  xkbOptionsString = lib.concatStringsSep "," xkbOptions;

  hyprlandInputPath = lib.optional (hyprland.configType == "lua") "config" ++ [ "input" ];
  hyprlandKbFile = hyprlandInputPath ++ [ "kb_file" ];

  # The input blocks that apply to all keyboards and have a keymap file.
  swayFileInputs = lib.filter (name: (sway.config.input.${name} or { }) ? xkb_file) (
    lib.optionals (sway.config != null) [
      "*"
      "type:keyboard"
    ]
  );
in
{
  options.i18n.abnt2ext = {
    enable = lib.mkEnableOption null // {
      description = ''
        Whether to enable the ABNT2 Extended keyboard layout.

        It is installed for the programs that use libxkbcommon, such as
        Wayland compositors. X11 sessions do not find it there, and need it
        installed system-wide.
      '';
    };

    capsLockAsControl = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether Caps Lock acts as Control in the compositors configured by this
        module.
      '';
    };

    xkbOptions = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "compose:menu" ];
      description = ''
        Further XKB options for the compositors configured by this module.
      '';
    };

    hyprland.enable = lib.mkOption {
      type = lib.types.bool;
      default = hyprland.enable;
      defaultText = lib.literalExpression "config.wayland.windowManager.hyprland.enable";
      description = ''
        Whether to use ABNT2 Extended in Hyprland. Explicit settings in
        {option}`wayland.windowManager.hyprland.settings` take precedence.
      '';
    };

    sway.enable = lib.mkOption {
      type = lib.types.bool;
      default = sway.enable;
      defaultText = lib.literalExpression "config.wayland.windowManager.sway.enable";
      description = ''
        Whether to use ABNT2 Extended in Sway. Explicit settings in
        {option}`wayland.windowManager.sway.config.input` take precedence.

        This turns off {option}`wayland.windowManager.sway.checkConfig` by
        default, because the check does not find custom layouts.
      '';
    };

    kde.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to use ABNT2 Extended in KDE Plasma. Explicit settings in
        {option}`qt.kde.settings` take precedence.

        This changes {file}`kxkbrc` in {option}`xdg.configHome`. Plasma reads
        the changes at the next login. The settings stay in the file after this
        option is disabled.
      '';
    };

    keymap = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      default = pkgs.callPackage ../../pkgs/abnt2ext/keymap.nix { inherit abnt2ext xkbOptions; };
      defaultText = lib.literalMD "keymap compiled from the `abnt2ext` symbols file";
      description = ''
        Complete XKB keymap file, for programs that cannot load a layout by its
        name. It is only built if something uses it.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    xdg.configFile."xkb/symbols/abnt2ext".source = "${abnt2ext}/share/X11/xkb/symbols/abnt2ext";

    # null deletes the key: activation changes the file in place, so values from
    # System Settings or an earlier configuration would stay. A variant of
    # another layout would keep this one from loading.
    qt.kde.settings = lib.mkIf cfg.kde.enable {
      kxkbrc.Layout = lib.mapAttrs (_: lib.mkDefault) {
        LayoutList = "abnt2ext";
        VariantList = null;
        Options = if xkbOptions == [ ] then null else xkbOptionsString;
        # Without it, KWin ignores Options.
        ResetOldOptions = true;
        Use = true;
      };
    };

    wayland.windowManager = {
      hyprland.settings = lib.mkIf cfg.hyprland.enable (
        lib.setAttrByPath hyprlandInputPath (
          {
            kb_layout = lib.mkDefault "abnt2ext";
          }
          // lib.optionalAttrs (xkbOptions != [ ]) {
            kb_options = lib.mkDefault xkbOptionsString;
          }
        )
      );
      sway = lib.mkIf cfg.sway.enable {
        # Not in config.input: config may be null, and there these settings
        # would override the ones for all devices, "*". Here, any later
        # setting takes precedence.
        extraConfigEarly = lib.concatLines (
          [
            ''input "type:keyboard" {''
            "  xkb_layout abnt2ext"
          ]
          ++ lib.optional (xkbOptions != [ ]) "  xkb_options ${xkbOptionsString}"
          ++ [ "}" ]
        );
        # The check runs in the build sandbox, which does not have the layout.
        checkConfig = lib.mkDefault false;
      };
    };

    warnings =
      map
        (option: ''
          `${option}` is set, so the compositor ignores the layout and options from
          `i18n.abnt2ext`. Remove it to use them.
        '')
        (
          lib.optional (
            cfg.hyprland.enable && lib.hasAttrByPath hyprlandKbFile hyprland.settings
          ) "wayland.windowManager.hyprland.settings.${lib.showOption hyprlandKbFile}"
          ++ lib.optionals cfg.sway.enable (
            map (name: ''wayland.windowManager.sway.config.input."${name}".xkb_file'') swayFileInputs
          )
        );
  };
}
