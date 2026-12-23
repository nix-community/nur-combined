{
  emacs,
  mkEmacsPackage,
  ...
}:
let
  # updated 2026-12-23
  upstream = builtins.getFlake "github:nagy/org-jxl-images.el/ee8762057f62e78c6aee4efbc5c2be00cc16f43c";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "org-jxl-images";
  lastModifiedDate = upstream.lastModifiedDate;
}).package
