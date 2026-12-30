# to fix sha256 (in case the updater glitches):
# - delete `sha256` or set `sha256 = "";`
# - nix-build -A hello
#   => it will fail, `hash mismatch ... got: sha256-xyz`
# - past that hash back into the `sha256` field
{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "bb52cd490fb0f09f2a33ff9fc97c24d4ad439f7e";
  sha256 = "sha256-ck8qx4tCMxelYf9xW0e3bu318aKEMZBeNhexWdAJfXY=";
  version = "unstable-2026-12-30";
  branch = "master";
}
