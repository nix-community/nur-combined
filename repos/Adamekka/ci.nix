# Lists the packages that CI builds with the current nixos-unstable.
{
  pkgs ? import <nixpkgs> { },
}:

# Nix refuses to evaluate unfree packages by default, so CI checks those separately.
builtins.filter (package: !package.meta.broken && !package.meta.unfree) (
  builtins.attrValues (import ./default.nix { inherit pkgs; })
)
