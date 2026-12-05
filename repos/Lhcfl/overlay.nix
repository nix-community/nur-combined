# 只想要单个包时，可以把本文件当作 nixpkgs overlay 使用，
# 而不必引入整个 nur.repos.<name> 命名空间。
final: prev:
let
  isReserved =
    n:
    builtins.elem n [
      "lib"
      "overlays"
      "nixosModules"
      "homeModules"
      "darwinModules"
      "flakeModules"
    ];
  nurAttrs = import ./default.nix { pkgs = prev; };
in
builtins.listToAttrs (
  map (n: {
    name = n;
    value = nurAttrs.${n};
  }) (builtins.filter (n: !isReserved n) (builtins.attrNames nurAttrs))
)
