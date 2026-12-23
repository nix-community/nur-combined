{
  emacs,
  mkEmacsPackage,
  ...
}:
let
  # updated 2026-12-22
  upstream = builtins.getFlake "github:nagy/org-jxl-images.el/deaedaff4d5c26be24133bbb404cec7f1f64fcc1";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "org-jxl-images";
  lastModifiedDate = upstream.lastModifiedDate;
}).package
