{
  emacs,
  mkEmacsPackage,
  evil,
  ts,
  ...
}:
let
  # updated 2026-12-22
  upstream = builtins.getFlake "github:nagy/emacs-list-mode/6169e513d3cdd7b309379fa3714e105428cc0b90";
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
