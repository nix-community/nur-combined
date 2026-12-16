{
  pkgs,
  magit-section,
  nix-mode,
  ...
}:
(builtins.getFlake "github:nagy/nixos.el/f0e6a849335e13ae88ec665da9da4d52ae61450b")
.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs
  {
    packageRequires = [
      magit-section
      nix-mode
    ];
  }
