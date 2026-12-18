{
  emacs,
  mkEmacsPackage,
  evil,
  ts,
  ...
}:
let
  # updated 2026-12-15
  upstream = builtins.getFlake "github:nagy/emacs-list-mode/aebd12dd71caa26d5da769f1f3035efdd8cff6bb";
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
