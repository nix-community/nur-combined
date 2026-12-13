{
  emacs,
  mkEmacsPackage,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/emacs-pictl/0722606da3eb3769c0f3181c381251354c2f7f1c";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "pictl";
  lastModifiedDate = upstream.lastModifiedDate;
}).package
