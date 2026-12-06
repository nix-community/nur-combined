{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "aa6a30dba3c139f3b934cadd8c8a473d776edd05";
  sha256 = "sha256-982IXXm4Bb8/f2GHThdGd7mVwFsrth8oOzMSIflgOUA=";
  version = "unstable-2026-12-05";
  branch = "staging-next";
}
