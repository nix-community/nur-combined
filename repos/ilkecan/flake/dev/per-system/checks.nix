{
  lib,
  ...
}:

{
  imports = [
    ./checks/pre-commit.nix
  ];

  perSystem =
    { config, ... }:
    {
      checks = lib.mapAttrs' (name: lib.nameValuePair "package-${name}") config.packagePlatforms.build;
    };
}
