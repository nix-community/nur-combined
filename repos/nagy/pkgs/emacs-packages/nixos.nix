{
  pkgs,
  magit-section,
  nix-mode,
  ...
}:
(builtins.getFlake "github:nagy/nixos.el/d4dbb2648cdee100b222bd6023524be4728dfae6")
.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs
  {
    packageRequires = [
      magit-section
      nix-mode
    ];
  }
