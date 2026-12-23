{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-20
  upstream = builtins.getFlake "github:nagy/emacs-buffer-url/b475805f993ebfebc87f136e7eabc9b66041ac1c";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "buffer-url";
  lastModifiedDate = upstream.lastModifiedDate;
  checkInputs = [ pkgs.git ];
}).package
