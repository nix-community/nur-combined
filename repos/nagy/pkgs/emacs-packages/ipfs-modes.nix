{ pkgs, emacs, ... }:
(builtins.getFlake "github:nagy/emacs-ipfs-modes/cb48b4f10815407aeca133c6faf900ad1a0ad64b")
.packages.${pkgs.stdenv.hostPlatform.system}.default.override
  {
    inherit emacs;
  }
