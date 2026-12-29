{ pkgs }:

# updated 2026-12-29
(builtins.getFlake "github:nagy/libtickdata/df4544ad09a561ba0911901b61ae36f2ccfce74f")
.packages.${pkgs.stdenv.hostPlatform.system}.tickdata-cli
