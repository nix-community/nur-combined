{
  description = "My personal NUR repository";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  inputs.flake-parts.url = "github:hercules-ci/flake-parts";

  outputs =
    {
      flake-parts,
      ...
    }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        flake-parts.flakeModules.partitions
        ./modules
      ];

      # The inputs in ./dev are only for the checks, and do not end up in the
      # lock files of flakes that use this one.
      partitionedAttrs.checks = "dev";
      partitionedAttrs.devShells = "dev";
      partitions.dev = {
        extraInputsFlake = ./dev;
        module = ./dev/checks.nix;
      };

      systems = [
        "x86_64-linux"
        "i686-linux"
        "aarch64-linux"
        "armv6l-linux"
        "armv7l-linux"
      ];

      perSystem =
        {
          lib,
          pkgs,
          system,
          ...
        }:
        {
          packages = lib.filterAttrs (_: lib.isDerivation) (import ./. { inherit pkgs system; });

          formatter = pkgs.writeShellScriptBin "nur-packages-formatter" ''
            set -e
            cd "$(${lib.getExe pkgs.gitMinimal} rev-parse --show-toplevel)"
            ${lib.getExe pkgs.nixfmt-tree}
            ${lib.getExe pkgs.prettier} --write '**/*.md'
            ${lib.getExe pkgs.shfmt} -w .
            ${lib.getExe pkgs.ruff} format .
            ${lib.getExe pkgs.just} --unstable --fmt
          '';
        };
    };
}
