{ pkgs, emacs, ... }:
(builtins.getFlake "github:nagy/emacs-network-modes/bd65df74a156cbe575cc8d893ca0c21173922bf1")
.packages.${pkgs.stdenv.hostPlatform.system}.default.override
  {
    inherit emacs;
  }
