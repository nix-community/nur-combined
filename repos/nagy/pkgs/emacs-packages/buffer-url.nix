{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-24
  upstream = builtins.getFlake "github:nagy/emacs-buffer-url/78a1d1e539d43a1f9bc4dc5fc4c5a43afad285d1";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "buffer-url";
  lastModifiedDate = upstream.lastModifiedDate;
  checkInputs = [ pkgs.git ];
}).package
