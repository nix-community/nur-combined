{
  ...
}:

let
  flakeModules = (import ../../../modules).flake;
in
{
  imports = [
    flakeModules.nixpkgs-vet
  ];

  perSystem =
    { config, ... }:
    {
      nixpkgsVet = {
        enable = true;
        packages = config.packagePlatforms.available;
        packageFile = name: "packages/${name}/package.nix";
      };
    };
}
