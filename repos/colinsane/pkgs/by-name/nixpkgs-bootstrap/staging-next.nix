{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "da30ef4105cc47a8925f2b93073df5f5007e3dec";
  sha256 = "sha256-C4d0IGyfAZeNocKA9uPlf/cNQMLL1JbBcLAKCC78qJU=";
  version = "unstable-2026-12-01";
  branch = "staging-next";
}
