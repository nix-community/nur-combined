{
  flake-parts-lib,
  lib,
  ...
}:

let
  name = "nix-fast-build";
in
{
  options.perSystem = flake-parts-lib.mkPerSystemOption (
    { pkgs, ... }:
    {
      options.${name} = {
        package = lib.mkPackageOption pkgs "nix-fast-build" { };

        cachixPackage = lib.mkPackageOption pkgs "cachix" { };

        args = lib.mkOption {
          type = lib.types.submodule {
            freeformType =
              with lib.types;
              let
                value = oneOf [
                  bool
                  int
                  str
                ];
              in
              attrsOf (
                nullOr (oneOf [
                  value
                  (listOf value)
                  (attrsOf (either value (listOf value)))
                ])
              );

            options.cachix-cache = lib.mkOption {
              type = with lib.types; nullOr str;
              default = null;
              example = "mycache";
              description = "Cachix cache to push the built paths to. If set, `cachixPackage` is added to {env}`PATH`.";
            };
          };
          default = { };
          example = {
            skip-cached = true;
            option.extra-substituters = [ "https://nix-community.cachix.org" ];
          };
          description = ''
            Command line arguments of {command}`nix-fast-build`.
            Values are rendered with `lib.cli.toCommandLineGNU`.
            Flags that take two values, such as `--option`, take an attribute set.
            `option.<name> = <value>` becomes `--option <name> <value>`.
            Lists in it are joined with spaces, as in {file}`nix.conf`.
          '';
        };
      };
    }
  );

  config.perSystem =
    { config, pkgs, ... }:
    let
      cfg = config.${name};

      # Lists are joined with spaces, as in `nix.conf`.
      formatValue =
        v:
        if lib.isList v then
          lib.concatMapStringsSep " " formatValue v
        else
          lib.generators.mkValueStringDefault { } v;

      args = lib.concatLists (
        lib.mapAttrsToList (
          flag: value:
          # Flags such as `--option name value` take two values.
          if lib.isAttrs value then
            lib.concatLists (
              lib.mapAttrsToList (attr: v: [
                "--${flag}"
                attr
                (formatValue v)
              ]) value
            )
          else
            lib.cli.toCommandLineGNU { } { ${flag} = value; }
        ) cfg.args
      );

      program = pkgs.writeShellApplication {
        inherit name;

        runtimeInputs = [
          cfg.package
        ]
        ++ lib.optional (cfg.args.cachix-cache != null) cfg.cachixPackage;

        text = ''
          nix-fast-build ${lib.escapeShellArgs args} "$@"
        '';
      };
    in
    {
      apps.${name} = {
        program = lib.getExe program;
        meta.description = lib.mkDefault "Run nix-fast-build";
      };
    };
}
