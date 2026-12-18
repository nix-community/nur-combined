# to fix sha256 (in case the updater glitches):
# - delete `sha256` or set `sha256 = "";`
# - nix-build -A hello
#   => it will fail, `hash mismatch ... got: sha256-xyz`
# - past that hash back into the `sha256` field
{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "95ee58d991d9b1476319e78ffa55e24263977c0a";
  sha256 = "sha256-/MKV2+oyHHI0VL7jFk1vG9vHxZ3pK3FIOzfoeqKyl30=";
  version = "unstable-2026-12-16";
  branch = "master";
}
