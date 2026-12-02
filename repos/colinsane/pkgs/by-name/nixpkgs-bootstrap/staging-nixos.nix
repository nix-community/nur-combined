{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "20d26f5a2e60e1ed6f25d169e7fa9c496e8c1df0";
  sha256 = "sha256-BxEltsaYVcIqzNtvpyRpzE2BEIKK7JjZsR6WLnP1Ouw=";
  version = "unstable-2026-12-01";
  branch = "staging-nixos";
}
