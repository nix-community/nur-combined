{
  pkgs,
  magit-section,
  nix-mode,
  ...
}:
(builtins.getFlake "github:nagy/nixos.el/93d05a41c9b8ae103599f052e1310c032cf14a83")
.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs
  {
    packageRequires = [
      magit-section
      nix-mode
    ];
  }
