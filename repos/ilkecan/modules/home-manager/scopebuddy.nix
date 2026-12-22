{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.scopebuddy;

  lib' = import ../../lib.nix { inherit lib; };

  configOptions = {
    environment = lib.mkOption {
      type =
        with lib.types;
        attrsOf (
          nullOr (oneOf [
            str
            int
          ])
        );
      default = { };
      example = {
        XKB_DEFAULT_LAYOUT = "us";
        TZ = null;
      };
      description = ''
        Environment variables exported for gamescope and the game. A `null` value unsets the variable.
      '';
    };

    settings = lib.mkOption {
      type =
        with lib.types;
        attrsOf (oneOf [
          bool
          int
          str
        ]);
      default = { };
      example = {
        SCB_AUTO_HDR = true;
        SCB_DEBUG = true;
      };
      description = ''
        ScopeBuddy's own variables, such as `SCB_DEBUG`. They are not exported, so the game does not see them; use `environment` for variables meant for the game. Booleans are written as `1` and `0`. `SCB_CONF` and `SCB_STEAMARGIGNORE` have no effect here because ScopeBuddy uses them before loading the configuration files; set them in the launch options instead.
      '';
    };

    gamescopeArgs = lib.mkOption {
      type = with lib.types; nullOr (listOf str);
      default = null;
      example = [
        "-W"
        "1920"
        "-H"
        "1080"
        "-r"
        "120"
      ];
      description = ''
        Arguments for gamescope, written to `SCB_GAMESCOPE_ARGS`. ScopeBuddy ignores them when gamescope arguments are given before `--` in the launch options, unless `SCB_APPENDMODE` is set.
      '';
    };

    extraConfig = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = ''
        Bash appended to the configuration file. The game command is available in `$command`, including `extraCommandArgs` in an app configuration.
      '';
    };
  };

  appOptions = configOptions // {
    extraGamescopeArgs = lib.mkOption {
      type = with lib.types; listOf str;
      default = [ ];
      example = [ "--expose-wayland" ];
      description = ''
        Arguments appended to the profile's `SCB_GAMESCOPE_ARGS`. Like `gamescopeArgs`, they are ignored when gamescope arguments are given before `--` in the launch options, unless `SCB_APPENDMODE` is set.
      '';
    };

    extraCommandArgs = lib.mkOption {
      type = with lib.types; listOf str;
      default = [ ];
      example = [ "--launcher-skip" ];
      description = ''
        Arguments appended to the game command (Steam's `%command%`), which ScopeBuddy keeps in `$command`.
      '';
    };
  };

  toShellValue =
    value: if lib.isBool value then (if value then "1" else "0") else lib.escapeShellArg value;

  # ScopeBuddy passes the gamescope arguments and the command through `eval`,
  # so each argument is quoted once more.
  #
  # The leading spaces let app configurations append with `+=`.
  toEvalArgs =
    args: lib.escapeShellArg (lib.concatMapStrings (arg: " " + lib.escapeShellArg arg) args);

  renderConfig =
    c:
    lib.concatLines (
      lib.mapAttrsToList (
        name: value: if value == null then "unset ${name}" else "export ${name}=${toShellValue value}"
      ) c.environment
      ++ lib.mapAttrsToList (name: value: "${name}=${toShellValue value}") c.settings
      ++ lib.optional (c.gamescopeArgs != null) "SCB_GAMESCOPE_ARGS=${toEvalArgs c.gamescopeArgs}"
      # Only app configurations have the `extra*Args` options.
      ++ lib.optional (
        c.extraGamescopeArgs or [ ] != [ ]
      ) "SCB_GAMESCOPE_ARGS+=${toEvalArgs c.extraGamescopeArgs}"
      ++ lib.optional (c.extraCommandArgs or [ ] != [ ]) "command+= ${toEvalArgs c.extraCommandArgs}"
      ++ lib.optional (c.extraConfig != "") c.extraConfig
    );

  configFiles =
    dir: configs:
    lib.mapAttrs' (
      name: c: lib.nameValuePair "scopebuddy/${dir}${name}.conf" { text = renderConfig c; }
    ) configs;
in
{
  meta.maintainers = with lib.maintainers; [ ilkecan ];

  options.programs.scopebuddy = configOptions // {
    enable = lib.mkEnableOption "ScopeBuddy, a manager script for running games in gamescope";

    package = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = pkgs.scopebuddy or (lib'.repo.nurPackage pkgs "scopebuddy");
      defaultText = lib.literalMD "Use `pkgs.scopebuddy` if available. Otherwise, use `pkgs.nur.repos.ilkecan.scopebuddy` if available. If neither is available, use this repository's `scopebuddy` package, built with `pkgs`.";
      description = ''
        The ScopeBuddy package to install, or `null` to not install it.
      '';
    };

    profiles = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule { options = configOptions; });
      default = { };
      example = lib.literalExpression ''
        {
          noscope.environment.PROTON_ENABLE_WAYLAND = "1";
        }
      '';
      description = ''
        Configuration files other than `scb.conf`, which is configured by the top-level options. In Steam's Game Mode ScopeBuddy reads `gamemode.conf`. Otherwise it reads `<name>.conf` when `SCB_CONF=<name>.conf` is given in the launch options, or `noscope.conf` when `SCB_NOSCOPE=1` is given in the launch options or gamescope is not found. Each launch reads only one of these files, so the top-level options do not apply when another profile is used.
      '';
    };

    apps = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule { options = appOptions; });
      default = { };
      example = lib.literalExpression ''
        {
          "1674890".environment.TZ = null;
        }
      '';
      description = ''
        Per-game configuration, read after the profile and able to override it. Keys are Steam app IDs, `heroic/<appName>` and `ubisoft/<id>` for games ScopeBuddy detects from Heroic and Ubisoft Connect, or any value set as `SCB_APPID` in the launch options or the profile.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !cfg.profiles ? scb;
        message = "programs.scopebuddy.profiles.scb: configure `scb.conf` with the top-level `programs.scopebuddy` options.";
      }
    ];

    home.packages = lib.mkIf (cfg.package != null) [ cfg.package ];

    # ScopeBuddy switches to these profiles on its own (SCB_NOSCOPE=1 or no
    # gamescope, Game Mode) and writes an example profile to a missing one,
    # which would then block home-manager from managing that file.
    programs.scopebuddy.profiles = {
      gamemode = { };
      noscope = { };
    };

    xdg.configFile = {
      "scopebuddy/scb.conf".text = renderConfig cfg;
    }
    // configFiles "" cfg.profiles
    // configFiles "AppID/" cfg.apps;
  };
}
