{
  pkgs,
}:

let
  packages = pkgs.lib.packagesFromDirectoryRecursive {
    callPackage = pkgs.newScope packages;
    directory = ./packages;
  };
in
# NUR evaluates the repo without `pkgs` to reach its modules, so the attribute
# names must not depend on it. Every entry in ./packages is a directory, for
# which `packagesFromDirectoryRecursive` uses the directory name as is.
builtins.mapAttrs (name: _: packages.${name}) (builtins.readDir ./packages)
