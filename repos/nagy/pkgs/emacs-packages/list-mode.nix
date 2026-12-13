{
  emacs,
  mkEmacsPackage,
  evil,
  ts,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/emacs-list-mode/21c836d6d0f0e95599f6990b815091830b0ba44d";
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
