{
  config,
  flake-parts-lib,
  lib,
  options,
  self,
  withSystem,
  ...
}:

let
  name = "package-platforms";
  appName = "sync-${name}";
  checkName = "check-${name}";

  cfg = config.packagePlatforms;

  # The generated file, relative to the flake's root.
  file =
    # The app and the hook assume that the flake is at the root of the git
    # repository.
    assert lib.assertMsg (
      self.outPath == self.sourceInfo.outPath
    ) "`packagePlatforms.enable` requires the flake to be at the root of its git repository.";
    lib.removePrefix "${self}/" (toString cfg.file);

  description = "Regenerate ${file}";

  packagesPerSystem =
    { config, system, ... }:
    let
      # Names from the generated file, because filtering by `meta` would
      # force every package.
      packagesWhere =
        predicate:
        lib.intersectAttrs (lib.filterAttrs (
          _: predicate
        ) cfg.recorded.bySystem.${system}) config.packagePlatforms.packages;
    in
    {
      packagePlatforms = {
        available = packagesWhere (entry: entry.available);
        build = packagesWhere (entry: entry.build);
      };
    };

  appPerSystem =
    { pkgs, system, ... }:
    let
      program = pkgs.writeShellApplication {
        name = appName;

        runtimeInputs = with pkgs; [ jq ];

        # Written only after the evaluation succeeds, so that a failed
        # evaluation leaves the file intact.
        text = ''
          cd "$(git rev-parse --show-toplevel)"
          # `#.` skips Nix's search in `packages`, whose names can come from
          # the file this writes, so it works even when that file is invalid.
          platforms=$(nix eval --json .#.apps.${system}.${appName}.meta.byPackage | jq -S .)
          printf '%s\n' "$platforms" > ${lib.escapeShellArg file}
        '';
      };
    in
    {
      apps.${appName} = {
        program = lib.getExe program;
        meta = {
          inherit description;
          # Exposed so that the program evaluates it at run time.
          #
          # Per package, like the `meta.platforms` and `meta.hydraPlatforms` it
          # is derived from, even though its readers look up one system at a
          # time.
          inherit (cfg.evaluated) byPackage;
        };
      };
    };

  checkPerSystem =
    { pkgs, system, ... }:
    let
      # Only this system's entries, because CI evaluates the checks of every
      # system.
      expected = cfg.evaluated.bySystem.${system};
      actual = cfg.recorded.bySystem.${system};
      stale = lib.filter (
        name:
        builtins.addErrorContext "while checking the platforms of package '${name}'" (
          expected.${name} or null != actual.${name} or null
        )
      ) (lib.attrNames (expected // actual));
    in
    {
      checks.${checkName} = pkgs.runCommand checkName { } (
        assert lib.assertMsg (stale == [ ]) ''
          `${file}` is out of date for ${system}: ${lib.concatStringsSep ", " stale}
          Run `nix run .#${appName}`.
        '';
        ''
          touch $out
        ''
      );
    };

  gitHookPerSystem =
    { config, ... }:
    {
      packagePlatforms.gitHook =
        lib.mapAttrs (_: lib.mkDefault) {
          enable = true;
          inherit description;
          entry = config.apps.${appName}.program;
          pass_filenames = false;
          # The generated file is included so that hand edits and merge
          # conflicts get regenerated.
          files = "^(${
            lib.concatStringsSep "|" (
              map lib.escapeRegex [
                "flake.lock"
                file
              ]
              ++ cfg.hookFiles
            )
          })$";
        }
        // {
          # git-hooks.nix also defines `raw`. Its definition would replace this
          # one if `mkDefault` wrapped all of `raw`.
          raw.include_deleted = lib.mkDefault true;
        }
        # a967d66 (2026-11-25) added `formatterConfigFile` and the hooks'
        # `formatter` option to git-hooks.nix.
        // lib.optionalAttrs (config.pre-commit.settings or { } ? formatterConfigFile) {
          formatter = lib.mkDefault false;
        };
    };
in
{
  options = {
    packagePlatforms = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Whether to record in `file` the systems where each package is available and the systems where CI should build it.
          The flake must be at the root of its git repository.

          This also adds the app `${appName}` and the check `${checkName}`.
          The app regenerates `file`.
          The check fails while `file` is out of date.
        '';
      };

      file = lib.mkOption {
        type = lib.types.path;
        example = lib.literalExpression "./package-platforms.json";
        description = ''
          The generated JSON file, inside the flake.
          It maps each package name to two lists of systems, `available` and `build`.
        '';
      };

      hookFiles = lib.mkOption {
        type = with lib.types; listOf str;
        default = [ ];
        example = [ "packages/[^/]+/package\\.nix" ];
        description = ''
          Regular expressions for the files whose changes can change the content of `file`.
          Each must match a whole path relative to the root of the git repository.
          `perSystem.packagePlatforms.gitHook` runs on changes to these files, `flake.lock` and `file`.
        '';
      };

      packageNames = lib.mkOption {
        type = with lib.types; listOf str;
        # The union of every system's names, because a package can be defined
        # on only some systems.
        default = lib.unique (
          lib.concatMap (
            system: withSystem system ({ config, ... }: lib.attrNames config.packagePlatforms.packages)
          ) config.systems
        );
        defaultText = lib.literalMD "the union of the attribute names of `perSystem.packagePlatforms.packages` across all systems";
        example = lib.literalExpression "lib.attrNames (lib.readDir ./packages)";
        description = ''
          The names of the packages to record in `file`.
          Other attributes of `perSystem.packagePlatforms.packages` are ignored.
          Setting this makes checking a single system faster, because the default looks up the names on every system.
        '';
      };

      # These are typed `raw` because only this module sets them, and type
      # checks would only slow down evaluation.
      evaluated = {
        byPackage = lib.mkOption {
          type = lib.types.raw;
          internal = true;
          readOnly = true;
          description = ''
            For each package, the systems where it is available and the systems where CI should build it, as written to `file`.
          '';
          example = {
            bitburner = {
              available = [
                "aarch64-linux"
                "x86_64-linux"
              ];
              build = [
                "aarch64-linux"
                "x86_64-linux"
              ];
            };
            fmodstudio = {
              available = [ "x86_64-linux" ];
              build = [ ];
            };
          };
        };

        bySystem = lib.mkOption {
          type = lib.types.raw;
          internal = true;
          readOnly = true;
          description = ''
            The same data as `evaluated.byPackage`, grouped by system.
          '';
          example = {
            x86_64-linux = {
              bitburner = {
                available = true;
                build = true;
              };
              fmodstudio = {
                available = true;
                build = false;
              };
            };
          };
        };
      };

      recorded.bySystem = lib.mkOption {
        type = lib.types.raw;
        internal = true;
        readOnly = true;
        description = ''
          The content of `file`, grouped by system.
          Can be used without forcing any package, but might be stale.
        '';
        inherit (options.packagePlatforms.evaluated.bySystem) example;
      };
    };

    perSystem = flake-parts-lib.mkPerSystemOption {
      options.packagePlatforms = {
        packages = lib.mkOption {
          # `raw` so that checking the type does not force the packages.
          type = with lib.types; lazyAttrsOf raw;
          example = lib.literalExpression "{ inherit (config.legacyPackages) foo bar; }";
          description = ''
            The package set that contains the packages to record in `file`.
            Don't filter it by attribute values, because a single package that throws would then break the whole set.
            This is the case even if the filter only reads `meta`.
            Filtering by attribute names is fine.
            The set can include packages that are unavailable on this system, so there is no need to filter them out.
          '';
        };

        available = lib.mkOption {
          type = lib.types.raw;
          readOnly = true;
          description = ''
            The subset of `packages` that `file` lists as available on this system.
            Listing its attribute names forces no package.
          '';
        };

        build = lib.mkOption {
          type = lib.types.raw;
          readOnly = true;
          description = ''
            The subset of `available` that `file` lists for CI to build on this system.
            It excludes the packages whose `meta.hydraPlatforms` doesn't contain this system.
            Listing its attribute names forces no package.
          '';
        };

        gitHook = lib.mkOption {
          # `attrsOf` would resolve each attribute as its own option value, which
          # removes its `mkDefault`. Use `raw` to keep `mkDefault` for the hook's
          # options.
          type = lib.types.raw;
          readOnly = true;
          description = ''
            A git-hooks.nix hook that runs the app `${appName}`.
            Use it where git-hooks.nix is imported, for example as `pre-commit.settings.hooks.${name} = config.packagePlatforms.gitHook`.
          '';
        };
      };
    };
  };

  config = lib.mkIf cfg.enable {
    packagePlatforms = {
      evaluated = {
        byPackage =
          let
            inherit (cfg.evaluated) bySystem;
          in
          lib.genAttrs cfg.packageNames (name: {
            available = lib.filter (system: bySystem.${system}.${name}.available) config.systems;
            build = lib.filter (system: bySystem.${system}.${name}.build) config.systems;
          });

        bySystem = lib.genAttrs config.systems (
          system:
          withSystem system (
            { config, pkgs, ... }:
            let
              inherit (config.packagePlatforms) packages;
            in
            lib.genAttrs cfg.packageNames (
              name:
              let
                package = packages.${name};
                # A platform instead of a bare system, so that platform patterns
                # in `meta` can match.
                available = packages ? ${name} && lib.meta.availableOn pkgs.stdenv.hostPlatform package;
              in
              {
                inherit available;
                build = available && lib.elem system (package.meta.hydraPlatforms or [ system ]);
              }
            )
          )
        );
      };

      recorded.bySystem =
        let
          recorded = lib.importJSON cfg.file;
        in
        lib.genAttrs config.systems (
          system:
          let
            isListed = lib.elem system;
          in
          lib.mapAttrs (_: entry: {
            available = isListed entry.available;
            build = isListed entry.build;
          }) recorded
        );
    };

    perSystem.imports = [
      appPerSystem
      checkPerSystem
      gitHookPerSystem
      packagesPerSystem
    ];
  };
}
