# The special attributes of this repository, in one place.
#
# NUR calls `lib`, `modules` and `overlays` special: they are copied as
# metadata instead of being exposed as packages.  This repository publishes its
# NixOS module set under the extra names the NUR *flake* output uses
# (`nixosModules`, and empty `homeModules`/`darwinModules`/`flakeModules`), so
# all of them belong in this list -- otherwise the overlay and `ci.nix` would
# copy modules into the package set as if they were derivations.
#
# Single source of truth for `default.nix`, `overlays/default.nix` and `ci.nix`.
# Everything listed here must stay readable without a package set: NUR imports
# the repository with a throwing `pkgs` when it only publishes modules (see
# pkgs/default.nix).
[
  "lib"
  "modules"
  "nixosModules"
  "homeModules"
  "darwinModules"
  "flakeModules"
  "overlays"
]
