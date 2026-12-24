{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "1275b618e0ec342468861011aee4acd215c8b759";
  sha256 = "sha256-0kIoe2odmQt6KCzuLAkh6mv7HyrYpecmqAyjnl8dUZ0=";
  version = "unstable-2026-12-24";
  branch = "staging-next";
}
