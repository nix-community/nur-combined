{
  emacs,
  mkEmacsPackage,
  evil,
  ts,
  ...
}:
let
  # updated 2026-12-29
  upstream = builtins.getFlake "github:nagy/emacs-list-mode/dcb7ec88aea11ea0610c1344f23ea8455e3a390c";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "list-mode";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [
    evil
    ts
  ];
}).package
