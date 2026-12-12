{ pkgs, emacs, ... }:
(builtins.getFlake "github:nagy/emacs-gitlab-modes/a01fc1d06d2590c073765febec28ad11ff594231")
.packages.${pkgs.stdenv.hostPlatform.system}.default.override
  {
    inherit emacs;
  }
