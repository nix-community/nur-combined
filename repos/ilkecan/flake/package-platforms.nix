{
  lib,
  self,
  ...
}:

let
  flakeModules = (import ../modules).flake;
in
{
  imports = [
    flakeModules.package-platforms
  ];

  packagePlatforms = {
    enable = true;
    file = ./package-platforms.json;
    hookFiles = [
      "flake/package-platforms\\.nix"
      "flake/systems\\.nix"
      "packages/[^/]+/package\\.nix"
    ];
    packageNames = lib.attrNames (lib.readDir "${self}/packages");
  };

  perSystem =
    { config, ... }:
    {
      packagePlatforms.packages = config.legacyPackages;
    };
}
