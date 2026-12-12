{ pkgs, emacs, ... }:
(builtins.getFlake "github:nagy/emacs-map-extras/c6077ca1bdab3ca88fb853097d4eec06df8bb275")
.packages.${pkgs.stdenv.hostPlatform.system}.map-extras.override
  {
    inherit emacs;
  }
