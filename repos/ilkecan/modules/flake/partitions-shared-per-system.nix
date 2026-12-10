{
  lib,
  withSystem,
  ...
}:

let
  partitionSubmodule =
    { config, ... }:
    let
      cfg = config.sharedPerSystem;
    in
    {
      options.sharedPerSystem = {
        moduleArgs = lib.mkOption {
          type = with lib.types; listOf str;
          default = [ ];
          example = [ "pkgs" ];
          description = ''
            Names of `perSystem` module arguments that the partition takes from the main flake's evaluation.
            The partition's own definitions of them are ignored.
          '';
        };

        options = lib.mkOption {
          type = with lib.types; listOf str;
          default = [ ];
          example = [ "legacyPackages" ];
          description = ''
            Names of top-level `perSystem` options whose values the partition takes from the main flake's evaluation.
            The partition's own definitions of them are ignored.
          '';
        };
      };

      config.module = lib.mkIf (cfg.moduleArgs != [ ] || cfg.options != [ ]) {
        perSystem =
          { system, ... }:
          {
            # `apply` replaces the values without forcing the partition's own
            # definitions of them. A `mkForce` definition would force those
            # only for the priority comparison, and then discard them.
            options = {
              _module.args = lib.mkOption {
                apply = args: args // withSystem system (lib.getAttrs cfg.moduleArgs);
              };
            }
            // lib.genAttrs cfg.options (
              name:
              lib.mkOption {
                apply = _: withSystem system ({ config, ... }: config.${name});
              }
            );
          };
      };
    };
in
{
  options.partitions = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule partitionSubmodule);
  };
}
