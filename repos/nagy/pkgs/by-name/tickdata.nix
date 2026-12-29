{ pkgs }:

# updated 2026-12-28
(builtins.getFlake "github:nagy/libtickdata/3f1fc0487b3aeee377f56856220c8b812cc815cc")
.packages.${pkgs.stdenv.hostPlatform.system}.tickdata-cli
