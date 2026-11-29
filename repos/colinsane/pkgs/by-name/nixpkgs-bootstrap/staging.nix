{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "f5b4ee2c19dd9c24cf59372be0cf43b18638d9c0";
  sha256 = "sha256-98ivOX91z/3+wC+57PVA823SZp3Nudi03P3aiaWlT2A=";
  version = "unstable-2026-11-29";
  branch = "staging";
}
