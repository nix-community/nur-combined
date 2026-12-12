{
  pkgs,
  magit-section,
  ...
}:
(builtins.getFlake "github:nagy/emacs-ctags-mode/6c8810be6bab00ce6acfab71f63048465e2c306e")
.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs
  {
    packageRequires = [ magit-section ];
  }
