{ pkgs }:

# updated 2026-12-24
(builtins.getFlake "github:nagy/libtickdata/29900d2afc0bfe8718b53e9bbfe353e8e747e173")
.packages.${pkgs.stdenv.hostPlatform.system}.tickdata-cli
