{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "bcc98961d3d7cdc03805dd3ccb9e7f72a8f8dcac";
  sha256 = "sha256-PEsRBy0ypnU1HCayMh2/ofuJ1AtNfgizkTZ8wSHCj3Q=";
  version = "unstable-2026-12-27";
  branch = "staging-nixos";
}
