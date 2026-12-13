{
  emacs,
  mkEmacsPackage,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/org-jxl-images.el/3f612bcb840dde90edb08ca2d057b912f809c776";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "org-jxl-images";
  lastModifiedDate = upstream.lastModifiedDate;
}).package
