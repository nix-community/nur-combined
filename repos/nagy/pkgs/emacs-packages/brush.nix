{
  emacs,
  mkEmacsPackage,
  pkgs,
  evil,
  list-mode,
  ...
}:
let
  # updated 2026-12-28
  upstream = builtins.getFlake "github:nagy/emacs-brush/e4e2ddefa877f07b9b7bb22f269516c942ad3a37";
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
