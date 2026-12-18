{
  emacs,
  mkEmacsPackage,
  evil,
  list-mode,
  ...
}:
let
  # updated 2026-12-15
  upstream = builtins.getFlake "github:nagy/emacs-openstack-modes/2148f3062266cce7c1b347cd4b05b7cab6c9563c";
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
