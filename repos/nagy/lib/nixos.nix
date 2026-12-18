{
  pkgs,
  lib ? pkgs.lib,
}:

rec {
  /*
    Render environment variables as `export NAME="value"` lines.  Null
    values are dropped, so callers can pass optional entries; `exclude`
    names variables to leave out.
  */
  mkExports =
    {
      variables,
      exclude ? [ ],
    }:
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (name: value: "export ${name}=\"${value}\"") (
        lib.filterAttrs (name: value: value != null && !(lib.elem name exclude)) variables
      )
    );

  /*
    Diff one evaluated configuration against a baseline configuration and
    render the result: a buildEnv of the packages the baseline lacks, the
    shell script pointing at it, and the intermediates.

    `config` is a NixOS `config`; `baseline` is the `config` of an empty
    evaluation.  Keeping this free of evaluation lets both the eval-config
    callers below and modules/buildenv.nix (which already runs inside an
    evaluation) use it.
  */
  mkEnvFromConfig =
    {
      config,
      baseline,
      name ? "nixos-diff-env",
    }:
    let
      newPkgs = lib.filter (
        pkg: !(lib.elem pkg baseline.environment.systemPackages)
      ) config.environment.systemPackages;
      buildEnv = pkgs.buildEnv {
        inherit name;
        paths = newPkgs;
      };
      diffedSessionVariables = lib.filterAttrs (
        name: value:
        !(baseline.environment.sessionVariables ? ${name})
        || baseline.environment.sessionVariables.${name} != value
      ) config.environment.sessionVariables;
      diffedFontPackages = lib.filter (
        font: !(lib.elem font baseline.fonts.packages)
      ) config.fonts.packages;

      # Fontconfig state of the target system.  Used to imitate the target
      # font setup from a shell, without `nixos-rebuild switch`.
      fontconfigEnable = config.fonts.fontconfig.enable;
      fontconfigEtc = lib.optionalString fontconfigEnable config.environment.etc.fonts.source;
      fontsConf =
        if fontconfigEnable then
          pkgs.makeFontsConf {
            fontDirectories = config.fonts.packages;
            # Impure host font directories break the imitation.
            impureFontDirectories = [ ];
            includes = [ "${fontconfigEtc}/conf.d" ];
          }
        else
          null;
      # Store files to point the shell at.  Entries whose producing module is
      # not imported come out null and are dropped by mkExports.
      extraVariables = {
        # Text-backed /etc entries already carry a store copy as `source`.
        GIT_CONFIG_SYSTEM = config.environment.etc.gitconfig.source or null;
        # Docker wants a directory holding config.json, so wrap the text.
        DOCKER_CONFIG =
          if config.environment.etc ? "docker/config.json" then
            pkgs.writeTextFile {
              name = "docker-config";
              destination = "/config.json";
              text = config.environment.etc."docker/config.json".text;
            }
            + "/config.json"
          else
            null;
        # Agent sandbox config.  Same payload the NixOS module writes to
        # /etc/agent/config.json, so the sandbox picks it up without a rebuild.
        AGENT_CONFIG = config.environment.etc."agent/config.json".source or null;
      };
      /*
        Shell setup: PATH-style variables into buildEnv, the target system's
        session variables, the /etc-file variables above, and the target font
        setup.  NIX_PATH is set here and a buildEnv terminfo replaces the
        host's, so both are left out of the diffed session variables.
      */
      envScript = pkgs.writeTextFile {
        name = "${name}-script";
        destination = "/env.sh";
        text = ''
          export PATH="${buildEnv}/bin:$PATH"
          export MANPATH="${buildEnv}/share/man:$MANPATH"
          export INFOPATH="${buildEnv}/share/info:$INFOPATH"
          export NIX_PATH="nixpkgs=${lib.cleanSource pkgs.path}:$NIX_PATH"
          ${mkExports {
            variables = diffedSessionVariables;
            exclude = [
              "TERMINFO_DIRS"
              "NIX_PATH"
            ];
          }}
          ${mkExports { variables = extraVariables; }}

          export TYPST_FONT_PATHS="${lib.makeSearchPath "share/fonts/opentype" config.fonts.packages}"
          ${lib.optionalString fontconfigEnable ''
            export FONTCONFIG_FILE="${fontsConf}"
            export FONTCONFIG_PATH="${fontconfigEtc}"
          ''}

        '';
      };
    in
    {
      inherit
        newPkgs
        buildEnv
        extraVariables
        envScript
        diffedSessionVariables
        diffedFontPackages
        fontconfigEnable
        fontconfigEtc
        fontsConf
        ;
    };

  /*
    Evaluate two NixOS configurations and produce a buildEnv containing
    only the packages that appear in the target but not in the empty
    ("baseline") evaluation.  Returns all intermediates so callers can
    also inspect session variables, fonts, etc.

    Callers pass the module arguments the target modules need as
    `specialArgs`, for example `{ inherit dot; }`.  Legacy entry points
    (default.nix) take inputs from NIX_PATH, flake callers from the flake
    inputs.
  */
  mkNixosBuildEnv =
    {
      specialArgs ? { },
      nixosEval ? import (pkgs.path + "/nixos/lib/eval-config.nix"),
      targetModules ? [ ],
      name ? "nixos-diff-env",
    }:
    let
      sysEmpty = nixosEval {
        inherit specialArgs;
        system = pkgs.stdenv.hostPlatform.system;
        modules = [
          { system.stateVersion = lib.mkDefault "26.05"; }
        ];
      };
      sys = nixosEval {
        inherit specialArgs;
        system = pkgs.stdenv.hostPlatform.system;
        modules = [
          { system.stateVersion = lib.mkDefault "26.05"; }
        ]
        ++ targetModules;
      };
    in
    mkEnvFromConfig {
      inherit name;
      config = sys.config;
      baseline = sysEmpty.config;
    }
    // {
      inherit sysEmpty sys;
    };

  /*
    mkNixosBuildEnv for the common case of a single module: returns the
    buildEnv carrying both the diffed packages and env.sh.  Every argument
    other than `module` is passed through, so the defaults stay defined in
    mkNixosBuildEnv alone.
  */
  mkBuildEnv =
    {
      name ? "nixos-diff-env",
      module,
      ...
    }@args:
    let
      result = mkNixosBuildEnv (
        builtins.removeAttrs args [ "module" ]
        // {
          targetModules = [ module ];
        }
      );
    in
    pkgs.buildEnv {
      inherit name;
      paths = [
        result.buildEnv
        result.envScript
      ];
    };
}
