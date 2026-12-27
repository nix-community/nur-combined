{
  emacs,
  mkEmacsPackage,
  ...
}:
let
  # updated 2026-12-26
  upstream = builtins.getFlake "github:nagy/emacs-ipfs-modes/9d42a791ad9f8502d3033e96592fc1859ec8af3e";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "cid-mode";
  lastModifiedDate = upstream.lastModifiedDate;
}).package
