{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "d4924b60018baec197d0f27c0a8a6ac85d878737";
  sha256 = "sha256-hXs0PkAk/Zu0umNr6HR9w3pZ4kf6j6WVmsfkcRuCsPA=";
  version = "unstable-2026-12-30";
  branch = "staging-next";
}
