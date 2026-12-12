{ pkgs, emacs, ... }:
(builtins.getFlake "github:nagy/tired/b7c9156179c9d98a672ee1458c6e870b4bdaa55c")
.packages.${pkgs.stdenv.hostPlatform.system}.default.override
  {
    inherit emacs;
  }
