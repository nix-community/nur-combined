{
  emacs,
  mkEmacsPackage,
  evil,
  ts,
  ...
}:
let
  # updated 2026-12-23
  upstream = builtins.getFlake "github:nagy/emacs-list-mode/30ece5002d0ba7fe600b91ae348e29a4da8f3945";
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
