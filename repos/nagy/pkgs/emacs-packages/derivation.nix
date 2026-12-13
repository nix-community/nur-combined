{
  emacs,
  mkEmacsPackage,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/derivation.el/d97d65c2118c09aec9f14fedd39d7dd8198ead4c";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "derivation";
  lastModifiedDate = upstream.lastModifiedDate;
}).package
