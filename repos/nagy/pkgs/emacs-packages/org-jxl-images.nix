{
  emacs,
  mkEmacsPackage,
  ...
}:
let
  # updated 2026-12-12
  upstream = builtins.getFlake "github:nagy/org-jxl-images.el/021d095e8a7d42367a92b4ff8a7bf3ed923ac1b3";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "org-jxl-images";
  lastModifiedDate = upstream.lastModifiedDate;
}).package
