# to fix sha256 (in case the updater glitches):
# - delete `sha256` or set `sha256 = "";`
# - nix-build -A hello
#   => it will fail, `hash mismatch ... got: sha256-xyz`
# - past that hash back into the `sha256` field
{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "86e38a3849282c1cc46ac42b608685be8293153c";
  sha256 = "sha256-4eZBE5rYQD2haisxt5JTkU18vE52SyFYyzn+JVRp7uE=";
  version = "unstable-2026-12-02";
  branch = "master";
}
