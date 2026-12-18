{ pkgs, emacs, ... }:
# updated 2026-12-15
(builtins.getFlake "github:nagy/emacs-network-modes/e6071bb5a87d67c22150d30c508f6f42ebd21992")
.packages.${pkgs.stdenv.hostPlatform.system}.default.override
  {
    inherit emacs;
  }
