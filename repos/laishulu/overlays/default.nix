# Named overlays of this repository.
#
# `nur.repos.<name>.overlays.<overlay-name>` exposes this attribute set, and the
# repository flake re-exports `overlays.default` from here, so there is exactly
# one implementation.  The argument names must be `final` and `prev`, otherwise
# `nix flake check` rejects the overlay.
{
  # The whole package set of this repository, applied as an overlay.  Only the
  # attributes listed in ../specialAttrs.nix are left out: they are metadata
  # (`lib`, `modules`, `nixosModules`, ...), not packages, and copying them into
  # `pkgs` would put modules into the package set.
  default = final: prev:
    let
      specialAttrs = import ../specialAttrs.nix;
      isSpecial = name: builtins.elem name specialAttrs;

      nurAttrs = import ../default.nix { pkgs = prev; };
    in
    builtins.listToAttrs (map
      (name: {
        inherit name;
        value = nurAttrs.${name};
      })
      (builtins.filter (name: !isSpecial name) (builtins.attrNames nurAttrs)));
}
