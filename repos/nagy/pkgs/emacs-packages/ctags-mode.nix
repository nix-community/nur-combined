{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/emacs-ctags-mode/6c8810be6bab00ce6acfab71f63048465e2c306e";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "ctags-mode";
  lastModifiedDate = upstream.lastModifiedDate;
  checkInputs = [ pkgs.writableTmpDirAsHomeHook ];
}).package
