{
  pkgs,
  magit-section,
  nix-mode,
  ...
}:
# updated 2026-12-23
(builtins.getFlake "github:nagy/nixos.el/f7f12f283fe315619c9368254d019cc8cc2fb716")
.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs
  {
    packageRequires = [
      magit-section
      nix-mode
    ];
  }
