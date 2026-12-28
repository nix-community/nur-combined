# to fix sha256 (in case the updater glitches):
# - delete `sha256` or set `sha256 = "";`
# - nix-build -A hello
#   => it will fail, `hash mismatch ... got: sha256-xyz`
# - past that hash back into the `sha256` field
{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "8a6d559279454df4e22d7fb930d542ac40dc6245";
  sha256 = "sha256-ZmIpz8GhZkgqK9mk1p1ZHAccKT1Tp2ZaPp1M9P0u260=";
  version = "unstable-2026-12-27";
  branch = "master";
}
