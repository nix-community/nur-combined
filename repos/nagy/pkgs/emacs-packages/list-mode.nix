{
  emacs,
  mkEmacsPackage,
  evil,
  ts,
  ...
}:
let
  # updated 2026-12-24
  upstream = builtins.getFlake "github:nagy/emacs-list-mode/19cfcf32b2a67ccc9229426c92ac5a6a649817c5";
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
