{
  emacs,
  mkEmacsPackage,
  ...
}:
let
  # updated 2026-12-01
  upstream = builtins.getFlake "github:nagy/emacs-ipfs-modes/cb48b4f10815407aeca133c6faf900ad1a0ad64b";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "cid-mode";
  lastModifiedDate = upstream.lastModifiedDate;
}).package
