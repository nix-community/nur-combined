{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-01
  upstream = builtins.getFlake "github:nagy/emacs-buffer-url/db749f3b011d4f25c10f6c902c26db07f5aac604";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "buffer-url";
  lastModifiedDate = upstream.lastModifiedDate;
  checkInputs = [ pkgs.git ];
}).package
