# to fix sha256 (in case the updater glitches):
# - delete `sha256` or set `sha256 = "";`
# - nix-build -A hello
#   => it will fail, `hash mismatch ... got: sha256-xyz`
# - past that hash back into the `sha256` field
{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "a2bc81dfa2ad8a28beb277984ff7902f7d24755c";
  sha256 = "sha256-BF701r2T3zwAGY1x+slFJaED90SPQHzyBYcTa1xRRxY=";
  version = "unstable-2026-12-23";
  branch = "master";
}
