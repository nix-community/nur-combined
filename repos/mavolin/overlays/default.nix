{ lib }:
lib.pipe ./. [
  builtins.readDir
  (lib.filterAttrs (name: kind: kind == "directory"))
  (builtins.mapAttrs (name: kind: import ./${name}))
]
