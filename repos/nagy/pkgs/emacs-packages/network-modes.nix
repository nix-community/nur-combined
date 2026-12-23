{ pkgs, emacs, ... }:
# updated 2026-12-22
(builtins.getFlake "github:nagy/emacs-network-modes/b7bf9f01030e84fea59f3223e26d0406437c7604")
.packages.${pkgs.stdenv.hostPlatform.system}.default.override
  {
    inherit emacs;
  }
