{
  lib,
  ...
}:

let
  lib' = import ../../lib.nix { inherit lib; };
in
{
  perSystem =
    { config, pkgs, ... }:
    {
      pre-commit.settings.hooks.flint = lib.mapAttrs (_: lib.mkDefault) {
        name = "flint";
        description = "Fail if flake.lock locks multiple versions of the same repository";
        package = lib'.repo.nurPackage pkgs "flake-input-linter";
        entry = "${lib.getExe config.pre-commit.settings.hooks.flint.package} --fail-if-multiple-versions";
        files = "^flake\\.(nix|lock)$";
        pass_filenames = false;
      };
    };
}
