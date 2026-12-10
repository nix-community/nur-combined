{
  inputs,
  lib,
  ...
}:

let
  flakeModules = (import ../modules).flake;
in
{
  imports = [
    flakeModules.partitions-extra-inputs-from
    flakeModules.partitions-shared-per-system
  ];

  partitionedAttrs = {
    apps = "dev";
    checks = "dev";
    devShells = "dev";
  };

  partitions.dev = {
    module = ./dev;

    extraInputsFrom = {
      flake = ./dev;
      # The inputs of `dev/flake.nix` can't follow the main flake's, so some
      # are declared in both flakes. We override the shared inputs here to
      # prevent duplicate evaluation and make sure both sides use the same
      # revisions.
      overrides = { inherit (inputs) nixpkgs; };
    };

    # The partition normally instantiates its own nixpkgs, because the main
    # flake's `pkgs` reject unfree packages. But `NIXPKGS_ALLOW_UNFREE=1` in
    # impure evaluation allows unfree packages in every nixpkgs instance. In
    # that case the partition uses the main flake's `pkgs` and
    # `legacyPackages`. A command that evaluates outputs of both, like `nix
    # flake check`, then instantiates nixpkgs only once.
    sharedPerSystem = lib.mkIf (builtins.getEnv "NIXPKGS_ALLOW_UNFREE" == "1") {
      moduleArgs = [ "pkgs" ];
      options = [ "legacyPackages" ];
    };
  };
}
