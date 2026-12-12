{ pkgs, ... }:
(builtins.getFlake "github:nagy/emacs-ron-ts-mode/eb8a0a51bf636bbc3aa950492d4ef93f7ce38a41")
.packages.${pkgs.stdenv.hostPlatform.system}.ron-ts-mode
