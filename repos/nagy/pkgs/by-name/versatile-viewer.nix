{ pkgs }:

# updated 2026-12-26
(builtins.getFlake "github:nagy/versatile-viewer/1c5a0f37d74c9d48a66d22091ded1c5fc2831815")
.packages.${pkgs.stdenv.hostPlatform.system}.default
