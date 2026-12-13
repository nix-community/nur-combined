{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/emacs-map-extras/c6077ca1bdab3ca88fb853097d4eec06df8bb275";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "map-extras";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [ pkgs.emacsPackages.ts ];
  tests.byteCompile = true;
}).package
