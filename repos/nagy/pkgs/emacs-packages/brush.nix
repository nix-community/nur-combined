{
  emacs,
  mkEmacsPackage,
  pkgs,
  evil,
  list-mode,
  ...
}:
let
  # updated 2026-12-24
  upstream = builtins.getFlake "github:nagy/emacs-brush/c96f730f34558d1e619fcb0095fd45b163b5fa46";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "brush";
  lastModifiedDate = upstream.lastModifiedDate;
  packageRequires = [
    list-mode
    upstream.packages.${pkgs.stdenv.hostPlatform.system}.brush-module
  ];
  buildRequires = [ evil ];
  checkInputs = [ pkgs.coreutils ];
  tests.byteCompile = true;
}).package
