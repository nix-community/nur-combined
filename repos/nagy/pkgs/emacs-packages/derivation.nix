{
  emacs,
  mkEmacsPackage,
  ...
}:
let
  # updated 2026-12-15
  upstream = builtins.getFlake "github:nagy/derivation.el/961658097778ff9a79b3957af04dd0b13b1d52f7";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "derivation";
  lastModifiedDate = upstream.lastModifiedDate;
}).package
