{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "3deb73052905a58d920127bf61d0d430d4159983";
  sha256 = "sha256-ojmjxJ8n+aL2Nb4cDWUAqVEPp66O7ngSKc94njDziCM=";
  version = "unstable-2026-12-24";
  branch = "staging-nixos";
}
