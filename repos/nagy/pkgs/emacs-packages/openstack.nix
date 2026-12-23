{
  emacs,
  mkEmacsPackage,
  evil,
  list-mode,
  ...
}:
let
  # updated 2026-12-15
  upstream = builtins.getFlake "github:nagy/emacs-openstack-modes/479d1593a2a468e79d64a058c9f192bf65c647ca";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "openstack";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [
    evil
    list-mode
  ];
}).package
