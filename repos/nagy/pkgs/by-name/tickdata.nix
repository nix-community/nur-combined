{ pkgs }:

# updated 2026-12-25
(builtins.getFlake "github:nagy/libtickdata/d19f806397f6f10f458e6d4fe8741c727fab7834")
.packages.${pkgs.stdenv.hostPlatform.system}.tickdata-cli
