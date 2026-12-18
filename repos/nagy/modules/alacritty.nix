{
  pkgs,
  lib,
  ...
}:

# You will receive a package that has a `ala` terminal launcher and multiple scripts called
# `ala-${name}` as defined by the hmmodules argument. With these scripts you can switch the setting
# of the running terminal to that of the corresponding home-manager module setting

let
  alacrittyHighContrastColors = isDark: {
    primary = {
      background = if isDark then "0x000000" else "0xffffff";
      foreground = if isDark then "0xffffff" else "0x000000";
    };
    # Normal colors
    normal = {
      black = "0x000000";
      # # modus-themese fg colors
      # red = if isDark then "#ff5f59" else "#a60000";
      # green = if isDark then "#44bc44" else "#006800";
      # yellow = if isDark then "#d0bc00" else "#6f5500";
      # blue = if isDark then "#2fafff" else "#0031a9";
      # magenta = if isDark then "#feacd0" else "#721045";
      # cyan = if isDark then "#00d3d0" else "#005e8b";
      # modus-themese fg intense colors
      red = if isDark then "#ff5f5f" else "#d00000";
      green = if isDark then "#44df44" else "#008900";
      yellow = if isDark then "#efef00" else "#808000";
      blue = if isDark then "#338fff" else "0x0000ee";
      magenta = if isDark then "#ff66ff" else "#dd22dd";
      cyan = if isDark then "#00eff0" else "#008899";
      # white = "0xe5e5e5";
      white = "0xffffff";
    };
    # Bright colors
    bright = {
      black = "0x7f7f7f";
      # modus-themese fg intense colors
      red = if isDark then "#ff5f5f" else "#d00000";
      green = if isDark then "#44df44" else "#008900";
      yellow = if isDark then "#efef00" else "#808000";
      blue = if isDark then "#338fff" else "0x0000ee";
      magenta = if isDark then "#ff66ff" else "#dd22dd";
      cyan = if isDark then "#00eff0" else "#008899";
      white = "0xffffff";
    };
  };
  # naysayer color theme for Alacritty
  #
  # Based on the naysayer Emacs theme:
  # https://github.com/nickav/naysayer-theme.el/blob/master/naysayer-theme.el
  #
  # ANSI mapping:
  #   normal  = monokai accents from the theme palette
  #   bright  = lightened variants (dim grey for bright black)
  #   dim     = ~55% darkened normal colors (for dim text / tmux status)
  #
  # Palette: bg #062329, text #d1b897, selection #0000ff, panel #0b3335,
  # border #126367, strings #2ec09c, comments #44b340, constants #7ad0c6,
  # macros/punct #8cde94, keywords #ffffff, variables #c1d1e3.
  alacrittyNaysayerTheme = {
    colors = {
      primary = {
        # dark green-blue background, tan text
        background = "0x062329";
        foreground = "0xd1b897";
      };

      # Normal colors
      normal = {
        black = "0x062329";
        red = "0xf92672";
        green = "0xa6e22e";
        yellow = "0xe6db74";
        blue = "0x66d9ef";
        magenta = "0xfd5ff0";
        cyan = "0xa1efe4";
        white = "0xd1b897";
      };

      # Bright colors
      bright = {
        black = "0x93a7ab";
        red = "0xff5c8a";
        green = "0xc6f34f";
        yellow = "0xf5ed9c";
        blue = "0x93e7f7";
        magenta = "0xff9ef5";
        cyan = "0xc9f7f0";
        white = "0xf0e8da";
      };

      # Dim colors (darkened normal colors)
      dim = {
        black = "0x031317";
        red = "0x89153f";
        green = "0x5b7c19";
        yellow = "0x7f7840";
        blue = "0x387783";
        magenta = "0x8b3484";
        cyan = "0x59837d";
        white = "0x736553";
      };

      # naysayer selection: blue region, tan text
      selection = {
        text = "0xd1b897";
        background = "0x0000ff";
      };

      # naysayer cursor: white block (Emacs cursor face), tan glyph
      cursor = {
        text = "0xd1b897";
        cursor = "0xffffff";
      };

      # Unused config key
      # vi = {
      #   text = "0xd1b897";
      #   cursor = "0xffffff";
      # };

      # Search: monokai blue for the focused match, teal for others
      search = {
        matches = {
          foreground = "0xd1b897";
          background = "0x126367";
        };
        focused_match = {
          foreground = "0x062329";
          background = "0x66d9ef";
        };
        # Unused config key:
        # footer_bar = {
        #   foreground = "0xd1b897";
        #   background = "0x0b3335";
        # };
      };

      # URL/vi-mode hints: yellow start, orange end
      hints = {
        start = {
          foreground = "0x062329";
          background = "0xe6db74";
        };
        end = {
          foreground = "0x062329";
          background = "0xfd971f";
        };
      };
    };
  };
  alacrittyMyTheme = colors: {
    # Post about making alacritty responsive:
    # https://arslan.io/2021/02/15/automatic-dark-mode-for-terminal-applications/
    programs.alacritty = {
      enable = true;
      settings = {
        # disable url launcher
        hints.enabled = [ ];
        # 100k is the max
        scrolling = {
          history = 100 * 1000;
          multiplier = 30;
        };
        # xterm colors
        # https://github.com/eendroroy/alacritty-theme/blob/master/themes/xterm.yaml
        colors = colors;
        keyboard.bindings = [
          {
            key = "PageUp";
            mode = "Vi|~Search";
            action = "ScrollPageUp";
          }
          {
            key = "PageDown";
            mode = "Vi|~Search";
            action = "ScrollPageDown";
          }
          {
            key = "Home";
            mode = "Vi|~Search";
            action = "ScrollToTop";
          }
          {
            key = "End";
            mode = "Vi|~Search";
            action = "ScrollToBottom";
          }
          {
            key = "Slash";
            mode = "Vi|~Search";
            action = "SearchForward";
            # even this this entry is already in the default
            # configuration, because this line is not present there, the
            # bindings has no effect on qwertz keyboards.
            mods = "Shift";
          }
          {
            key = "K";
            mods = "Control|Shift";
            action = "ClearHistory";
          }
        ];
      };
    };
  };
  # A attrset of home-manager modules that define alacritty configs. You can switch to these with the
  # `ala-${name}` script.
  hmmodules = {
    modus-operandi = alacrittyMyTheme (alacrittyHighContrastColors false);
    modus-vivendi = alacrittyMyTheme (alacrittyHighContrastColors true);
    naysayer = alacrittyMyTheme alacrittyNaysayerTheme.colors;
  };
  getAlaText =
    hmmodule:
    let
      tomlFormat = pkgs.formats.toml { };
      cfg = hmmodule.programs.alacritty;
      tomlFile = tomlFormat.generate "alacritty.toml" cfg.settings;
    in
    pkgs.writeText "ala-config" (lib.replaceStrings [ "\\\\" ] [ "\\" ] (lib.readFile tomlFile));
  mkAlacrittySwitcher =
    name: hmmodule:
    (pkgs.writeShellScriptBin "ala-${name}" ''
      cat < '${getAlaText hmmodule}' > "$XDG_RUNTIME_DIR/alacritty-conf.toml"
    '');
  alacrittyCombined = pkgs.symlinkJoin {
    name = "ala-switchers";
    paths = [
      (pkgs.writeShellScriptBin "alacritty" ''
        exec ${pkgs.alacritty}/bin/alacritty \
          --option live_config_reload=true \
          --config-file "$XDG_RUNTIME_DIR/alacritty-conf.toml" "$@"
      '')
    ]
    ++ (lib.mapAttrsToList mkAlacrittySwitcher hmmodules)
    ++ [ pkgs.alacritty ];
  };
in
{
  imports = [ ./shortcommands.nix ];

  environment.systemPackages = [
    alacrittyCombined
  ];

}
