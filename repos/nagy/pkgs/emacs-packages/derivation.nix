{ pkgs, ... }:
(builtins.getFlake "github:nagy/derivation.el/d97d65c2118c09aec9f14fedd39d7dd8198ead4c")
.packages.${pkgs.stdenv.hostPlatform.system}.derivation
