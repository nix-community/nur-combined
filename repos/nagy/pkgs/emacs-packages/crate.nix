{ pkgs, ... }:
(builtins.getFlake "github:nagy/crate.el/c16725e1fbe619e99035550974e8e12d732766bb")
.packages.${pkgs.stdenv.hostPlatform.system}.crate
