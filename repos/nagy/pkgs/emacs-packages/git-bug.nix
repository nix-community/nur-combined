{ pkgs, emacs, ... }:
(builtins.getFlake "github:nagy/emacs-git-bug/5eb5ebbc8ac4a6172920426aacc7a683a53de60a")
.packages.${pkgs.stdenv.hostPlatform.system}.default.override
  {
    inherit emacs;
  }
