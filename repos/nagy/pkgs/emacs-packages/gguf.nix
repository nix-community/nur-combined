{
  emacs,
  mkEmacsPackage,
  ...
}:
let
  # updated 2026-12-02
  upstream = builtins.getFlake "github:nagy/gguf.el/2ce72f1edc96f7be3e41674b399ece7fc61ef2ef";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "gguf";
  lastModifiedDate = upstream.lastModifiedDate;
}).package
