{ pkgs }:
pkgs.lib.pipe ./. [
  builtins.readDir
  (pkgs.lib.filterAttrs (name: kind: kind == "directory"))
  (builtins.mapAttrs (name: kind: ./${name}))
  (builtins.mapAttrs (name: path: pkgs.callPackage path { }))
]
