{ pkgs }:

# updated 2026-12-29
(builtins.getFlake "github:nagy/libtickdata/7ff919f5506213fb537c88ff08f3a8e796adbb89")
.packages.${pkgs.stdenv.hostPlatform.system}.tickdata-cli
