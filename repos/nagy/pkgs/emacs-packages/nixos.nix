{
  pkgs,
  magit-section,
  nix-mode,
  ...
}:
# updated 2026-12-17
(builtins.getFlake "github:nagy/nixos.el/873cd3831080018aa82e7c2a80f1207a20068a37")
.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs
  {
    packageRequires = [
      magit-section
      nix-mode
    ];
  }
