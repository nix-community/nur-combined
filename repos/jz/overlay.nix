final: prev:
let
  isReserved =
    n:
    n == "lib"
    || n == "overlays"
    || n == "nixosModules"
    || n == "homeModules"
    || n == "darwinModules"
    || n == "flakeModules";
  nurAttrs = import ./default.nix { pkgs = prev; };
in
builtins.listToAttrs (
  map (n: {
    name = n;
    value = nurAttrs.${n};
  }) (builtins.filter (n: !isReserved n) (builtins.attrNames nurAttrs))
)
