# Evaluation tests of the Home Manager module, against stubs of the options that
# it uses.
{ pkgs }:
let
  inherit (pkgs) lib;

  abnt2ext = pkgs.callPackage ../../../pkgs/abnt2ext { };

  settingsOption = lib.mkOption {
    type = lib.types.attrsOf lib.types.anything;
    default = { };
  };

  stubs.options = {
    warnings = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    xdg.configFile = settingsOption;
    qt.kde.settings = settingsOption;
    wayland.windowManager = {
      hyprland = {
        enable = lib.mkEnableOption "Hyprland";
        configType = lib.mkOption {
          type = lib.types.enum [
            "hyprlang"
            "lua"
          ];
          default = "lua";
        };
        settings = settingsOption;
      };
      sway = {
        enable = lib.mkEnableOption "Sway";
        checkConfig = lib.mkOption {
          type = lib.types.bool;
          default = true;
        };
        config = lib.mkOption {
          type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
          default = { };
        };
        extraConfigEarly = lib.mkOption {
          type = lib.types.lines;
          default = "";
        };
      };
    };
  };

  eval =
    cfg:
    (lib.evalModules {
      modules = [
        ../home-manager.nix
        stubs
        {
          _module.args.pkgs = pkgs;
          i18n.abnt2ext.enable = true;
        }
        cfg
      ];
    }).config;

  sway = cfg: (eval cfg).wayland.windowManager.sway.extraConfigEarly;
  hyprland = cfg: (eval cfg).wayland.windowManager.hyprland.settings;
  kde = cfg: (eval cfg).qt.kde.settings;

  failures = lib.runTests {
    testNoCompositor = {
      expr =
        let
          config = eval { };
        in
        {
          source = config.xdg.configFile."xkb/symbols/abnt2ext".source;
          hyprland = config.wayland.windowManager.hyprland.settings;
          sway = config.wayland.windowManager.sway.extraConfigEarly;
          inherit (config) warnings;
        };
      expected = {
        source = "${abnt2ext}/share/X11/xkb/symbols/abnt2ext";
        hyprland = { };
        sway = "";
        warnings = [ ];
      };
    };

    testDisabled = {
      expr =
        let
          config = eval {
            i18n.abnt2ext.enable = lib.mkForce false;
            wayland.windowManager.sway.enable = true;
          };
        in
        {
          inherit (config.xdg) configFile;
          sway = config.wayland.windowManager.sway.extraConfigEarly;
        };
      expected = {
        configFile = { };
        sway = "";
      };
    };

    testKeymap = {
      expr =
        (eval {
          i18n.abnt2ext.capsLockAsControl = true;
          i18n.abnt2ext.xkbOptions = [ "compose:menu" ];
        }).i18n.abnt2ext.keymap.outPath;
      expected =
        (pkgs.callPackage ../../../pkgs/abnt2ext/keymap.nix {
          inherit abnt2ext;
          xkbOptions = [
            "caps:ctrl_modifier"
            "compose:menu"
          ];
        }).outPath;
    };

    testSway = {
      expr = sway { wayland.windowManager.sway.enable = true; };
      expected = ''
        input "type:keyboard" {
          xkb_layout abnt2ext
        }
      '';
    };

    testSwayOptions = {
      expr = sway {
        wayland.windowManager.sway.enable = true;
        i18n.abnt2ext.capsLockAsControl = true;
        i18n.abnt2ext.xkbOptions = [ "compose:menu" ];
      };
      expected = ''
        input "type:keyboard" {
          xkb_layout abnt2ext
          xkb_options caps:ctrl_modifier,compose:menu
        }
      '';
    };

    # For users who write the whole configuration in extraConfig.
    testSwayNullConfig = {
      expr =
        let
          config = eval {
            wayland.windowManager.sway.enable = true;
            wayland.windowManager.sway.config = null;
          };
        in
        {
          inherit (config) warnings;
          inherit (config.wayland.windowManager.sway) config;
          hasLayout = lib.hasInfix "xkb_layout abnt2ext" config.wayland.windowManager.sway.extraConfigEarly;
        };
      expected = {
        warnings = [ ];
        config = null;
        hasLayout = true;
      };
    };

    testSwayOff = {
      expr = sway {
        wayland.windowManager.sway.enable = true;
        i18n.abnt2ext.sway.enable = false;
      };
      expected = "";
    };

    # Sway applies the settings for all devices to the keyboards too.
    testSwayLeftoverFileForAll = {
      expr =
        lib.length
          (eval {
            wayland.windowManager.sway = {
              enable = true;
              config.input."*".xkb_file = "/old.xkb";
            };
          }).warnings;
      expected = 1;
    };

    # The check runs in a sandbox that does not have the layout.
    testSwayCheckConfig = {
      expr =
        let
          checkConfig =
            enable:
            (eval {
              wayland.windowManager.sway.enable = true;
              i18n.abnt2ext.sway = { inherit enable; };
            }).wayland.windowManager.sway.checkConfig;
        in
        map checkConfig [
          true
          false
        ];
      expected = [
        false
        true
      ];
    };

    testHyprlang = {
      expr = hyprland {
        wayland.windowManager.hyprland.enable = true;
        wayland.windowManager.hyprland.configType = "hyprlang";
        i18n.abnt2ext.capsLockAsControl = true;
      };
      expected.input = {
        kb_layout = "abnt2ext";
        kb_options = "caps:ctrl_modifier";
      };
    };

    testHyprlandLua = {
      expr = hyprland {
        wayland.windowManager.hyprland.enable = true;
        wayland.windowManager.hyprland.configType = "lua";
        i18n.abnt2ext.capsLockAsControl = true;
      };
      expected.config.input = {
        kb_layout = "abnt2ext";
        kb_options = "caps:ctrl_modifier";
      };
    };

    testKdeOffByDefault = {
      expr = kde { };
      expected = { };
    };

    testKdeDisabled = {
      expr = kde {
        i18n.abnt2ext.enable = lib.mkForce false;
        i18n.abnt2ext.kde.enable = true;
      };
      expected = { };
    };

    # null deletes what an earlier configuration left in the file.
    testKde = {
      expr = kde { i18n.abnt2ext.kde.enable = true; };
      expected.kxkbrc.Layout = {
        LayoutList = "abnt2ext";
        VariantList = null;
        Options = null;
        ResetOldOptions = true;
        Use = true;
      };
    };

    testKdeOptions = {
      expr =
        let
          layout =
            (kde {
              i18n.abnt2ext.kde.enable = true;
              i18n.abnt2ext.capsLockAsControl = true;
              i18n.abnt2ext.xkbOptions = [ "compose:menu" ];
            }).kxkbrc.Layout;
        in
        {
          inherit (layout) Options ResetOldOptions;
        };
      expected = {
        Options = "caps:ctrl_modifier,compose:menu";
        ResetOldOptions = true;
      };
    };

    testKdeExplicit = {
      expr =
        (kde {
          i18n.abnt2ext.kde.enable = true;
          qt.kde.settings.kxkbrc.Layout.LayoutList = "br";
        }).kxkbrc.Layout.LayoutList;
      expected = "br";
    };

    testLeftoverFile = {
      expr =
        let
          inherit
            (eval {
              wayland.windowManager.sway = {
                enable = true;
                config.input."type:keyboard".xkb_file = "/old.xkb";
              };
              wayland.windowManager.hyprland = {
                enable = true;
                configType = "hyprlang";
                settings.input.kb_file = "/old.xkb";
              };
            })
            warnings
            ;
        in
        {
          count = lib.length warnings;
          sway = lib.any (lib.hasInfix "xkb_file") warnings;
          hyprland = lib.any (lib.hasInfix "kb_file") (lib.filter (w: !lib.hasInfix "xkb_file" w) warnings);
        };
      expected = {
        count = 2;
        sway = true;
        hyprland = true;
      };
    };

    # In Lua, the input settings are under config.
    testLeftoverFileLua = {
      expr =
        let
          inherit
            (eval {
              wayland.windowManager.hyprland = {
                enable = true;
                configType = "lua";
                settings.config.input.kb_file = "/old.xkb";
              };
            })
            warnings
            ;
        in
        map (lib.hasInfix "wayland.windowManager.hyprland.settings.config.input.kb_file") warnings;
      expected = [ true ];
    };
  };
in
pkgs.runCommand "abnt2ext-home-manager-module-tests" { } (
  if failures == [ ] then
    "touch $out"
  else
    throw "failed tests: ${lib.generators.toPretty { } failures}"
)
