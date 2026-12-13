{
  emacs,
  mkEmacsPackage,
  evil,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/emacs-openstack-modes/06ec4a184af5fb84fca59642376e339ed35e9d00";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "openstack";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [ evil ];
}).package
