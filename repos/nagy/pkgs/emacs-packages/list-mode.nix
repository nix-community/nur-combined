{
  emacs,
  mkEmacsPackage,
  evil,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/emacs-list-mode/3e5017810cf5035ab7732af7dbcfc57f7d64c0c5";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "list-mode";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [ evil ];
}).package
