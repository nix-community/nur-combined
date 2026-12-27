{
  emacs,
  mkEmacsPackage,
  pkgs,
  evil,
  list-mode,
  ...
}:
let
  # updated 2026-12-27
  upstream = builtins.getFlake "github:nagy/emacs-brush/36cc55a82d1abf6396bb1ff320d72794ab7dd3fa";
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
