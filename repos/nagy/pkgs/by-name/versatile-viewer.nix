{ pkgs }:

# updated 2026-12-24
(builtins.getFlake "github:nagy/versatile-viewer/5bb9d3bb1fdf44c17ee45b586eea6c24e81fafbe")
.packages.${pkgs.stdenv.hostPlatform.system}.default
