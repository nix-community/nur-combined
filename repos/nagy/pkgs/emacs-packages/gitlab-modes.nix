{
  emacs,
  mkEmacsPackage,
  pkgs,
  evil,
  buffer-url,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/emacs-gitlab-modes/a01fc1d06d2590c073765febec28ad11ff594231";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "gitlab-modes";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [
    evil
    buffer-url
  ];
  checkInputs = [
    pkgs.git
    pkgs.writableTmpDirAsHomeHook
  ];
}).package
