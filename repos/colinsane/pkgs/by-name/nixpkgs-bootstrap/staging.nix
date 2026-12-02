{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "b0f5d0de86d6bd7e4fd40e8988b6d959155d0335";
  sha256 = "sha256-9cjYnG+gTbQCAGHb6zfGzVuI7bUFzTAj7xq0mBtgJzM=";
  version = "unstable-2026-12-01";
  branch = "staging";
}
