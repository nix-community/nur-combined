{ pkgs, ... }:
(builtins.getFlake "github:nagy/gguf.el/2ce72f1edc96f7be3e41674b399ece7fc61ef2ef")
.packages.${pkgs.stdenv.hostPlatform.system}.gguf
