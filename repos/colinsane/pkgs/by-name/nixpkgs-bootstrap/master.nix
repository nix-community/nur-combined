# to fix sha256 (in case the updater glitches):
# - delete `sha256` or set `sha256 = "";`
# - nix-build -A hello
#   => it will fail, `hash mismatch ... got: sha256-xyz`
# - past that hash back into the `sha256` field
{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "280ff4bc93c290ccbaa775b06ddf5f8516478446";
  sha256 = "sha256-ZNNfBhuKtZoTVFlmilj/DQCzUtoIw27FTR+M+o7z5IE=";
  version = "unstable-2026-11-29";
  branch = "master";
}
