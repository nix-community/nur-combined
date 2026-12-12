{ pkgs, emacs, ... }:
(builtins.getFlake "github:nagy/emacs-openstack-modes/06ec4a184af5fb84fca59642376e339ed35e9d00")
.packages.${pkgs.stdenv.hostPlatform.system}.default.override
  {
    inherit emacs;
  }
