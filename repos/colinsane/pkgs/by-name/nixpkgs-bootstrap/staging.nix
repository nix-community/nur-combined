{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "795b2f3d6ef6ea005a46933807249f6db787df0d";
  sha256 = "sha256-hrA4ETIQoOHjeWDxTUHxE0xscLeVd0Q0TTVdKLnlL2o=";
  version = "unstable-2026-12-05";
  branch = "staging";
}
