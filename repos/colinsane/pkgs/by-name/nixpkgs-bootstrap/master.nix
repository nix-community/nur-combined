# to fix sha256 (in case the updater glitches):
# - delete `sha256` or set `sha256 = "";`
# - nix-build -A hello
#   => it will fail, `hash mismatch ... got: sha256-xyz`
# - past that hash back into the `sha256` field
{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "214cb3b6bf9d5b0f23ca908af2a6d8ddd497e8e4";
  sha256 = "sha256-c0w0vB7O25bbqZ+mTOoc2A3dSXqZHz4eyX7f/WbklxM=";
  version = "unstable-2026-12-11";
  branch = "master";
}
