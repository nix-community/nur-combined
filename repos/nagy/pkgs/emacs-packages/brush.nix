{
  emacs,
  mkEmacsPackage,
  pkgs,
  evil,
  list-mode,
  ...
}:
let
  # updated 2026-12-22
  upstream = builtins.getFlake "github:nagy/emacs-brush/f7a57887b15dc4416d827c1ca40f53aa39bf8a67";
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
