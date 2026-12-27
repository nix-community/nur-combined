{ pkgs }:

# updated 2026-12-26
(builtins.getFlake "github:nagy/libtickdata/c49acbc74373293e7c34c362f289de7791afdba6")
.packages.${pkgs.stdenv.hostPlatform.system}.tickdata-cli
