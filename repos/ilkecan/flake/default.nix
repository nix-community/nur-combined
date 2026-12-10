{
  inputs,
  ...
}:

{
  imports = [
    # Without a `default` flake module, this breaks `nix flake check`:
    # https://github.com/hercules-ci/flake-parts/pull/285
    # inputs.flake-parts.flakeModules.flakeModules
    inputs.flake-parts.flakeModules.modules
    inputs.flake-parts.flakeModules.partitions

    ./args.nix
    ./flake-modules.nix
    ./home-modules.nix
    ./lib.nix
    ./modules.nix
    ./nixos-modules.nix
    ./package-platforms.nix
    ./partitions.nix
    ./per-system
    ./systems.nix
  ];
}
