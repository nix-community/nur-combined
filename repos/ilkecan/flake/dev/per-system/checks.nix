{
  lib,
  ...
}:

{
  imports = [
    ./checks/pre-commit.nix
    ./checks/upstream-status.nix
  ];

  perSystem =
    { config, ... }:
    {
      checks = lib.mapAttrs' (name: lib.nameValuePair "package-${name}") config.packagePlatforms.build;
    };
}
