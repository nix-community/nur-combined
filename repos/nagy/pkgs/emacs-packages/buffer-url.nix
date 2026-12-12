{ pkgs, emacs, ... }:
(builtins.getFlake "github:nagy/emacs-buffer-url/db749f3b011d4f25c10f6c902c26db07f5aac604")
.packages.${pkgs.stdenv.hostPlatform.system}.default.override
  {
    inherit emacs;
  }
