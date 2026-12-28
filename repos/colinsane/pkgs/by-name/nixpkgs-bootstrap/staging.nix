{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "644ade60bfe50ad764d387090d1d237ae88554c5";
  sha256 = "sha256-DIziEcyDOdc3QrHbR6KSKKra536PVPvixllNEDjDoo4=";
  version = "unstable-2026-12-27";
  branch = "staging";
}
