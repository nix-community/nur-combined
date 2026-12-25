{ pkgs }:

# updated 2026-12-25
(builtins.getFlake "github:nagy/versatile-viewer/ddcb754f322266b163ac528221692f87e5a599b0")
.packages.${pkgs.stdenv.hostPlatform.system}.default
