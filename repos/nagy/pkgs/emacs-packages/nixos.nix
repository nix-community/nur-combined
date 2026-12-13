{
  pkgs,
  magit-section,
  nix-mode,
  ...
}:
(builtins.getFlake "github:nagy/nixos.el/67b8e80526ea0478614308e4f45454bf551c6629")
.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs
  {
    packageRequires = [
      magit-section
      nix-mode
    ];
  }
