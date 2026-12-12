{ pkgs, emacs, ... }:
(builtins.getFlake "github:nagy/emacs-bruvtab/6baebf55bc2080e7b55d76d27c1ead1d546e0e45")
.packages.${pkgs.stdenv.hostPlatform.system}.bruvtab.override
  {
    inherit emacs;
  }
