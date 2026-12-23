{
  pkgs,
  magit-section,
  nix-mode,
  ...
}:
# updated 2026-12-20
(builtins.getFlake "github:nagy/nixos.el/c4b3f593ed76b9e19a5c06a55d7365424375bb6a")
.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs
  {
    packageRequires = [
      magit-section
      nix-mode
    ];
  }
