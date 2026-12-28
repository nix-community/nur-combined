{
  mkNixpkgs ? import ./mkNixpkgs.nix { },
}:
mkNixpkgs {
  rev = "b529353b564acc3718a4b5a47abd4fa24c0b98c6";
  sha256 = "sha256-1fb3D3MgBeJv0yS25Vbt7qznbTw3d7eWFomX71U4vgw=";
  version = "unstable-2026-12-27";
  branch = "staging-next";
}
