{ pkgs, ... }:
(builtins.getFlake "github:nagy/crate.el/a24c06daaaa8b59908f86bb36d7fd9a7bf2c36e9")
.packages.${pkgs.stdenv.hostPlatform.system}.crate
