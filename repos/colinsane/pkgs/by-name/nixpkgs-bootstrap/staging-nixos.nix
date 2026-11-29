{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "07c0d9a56f5fa234ccf3755a493efa80fa30b69e";
  sha256 = "sha256-L+xNZUhIz8firitv+h0Ku/MwdCcuQVRHiRO8k2nEk38=";
  version = "unstable-2026-11-29";
  branch = "staging-nixos";
}
