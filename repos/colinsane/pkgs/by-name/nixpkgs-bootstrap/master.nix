# to fix sha256 (in case the updater glitches):
# - delete `sha256` or set `sha256 = "";`
# - nix-build -A hello
#   => it will fail, `hash mismatch ... got: sha256-xyz`
# - past that hash back into the `sha256` field
{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "a714f56d816ddd685058b1518645f5cb21d96cbc";
  sha256 = "sha256-jC9TmPPQ4YdYl9ipVR/PwdYh380rmd75rZt352fXwSU=";
  version = "unstable-2026-12-05";
  branch = "master";
}
