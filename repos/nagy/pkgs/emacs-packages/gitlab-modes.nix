{
  emacs,
  mkEmacsPackage,
  pkgs,
  evil,
  buffer-url,
  list-mode,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/emacs-gitlab-modes/5e254c5eb91689a0d4a23e5e6604cd4489b772e0";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "gitlab-modes";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [
    evil
    buffer-url
    list-mode
  ];
  checkInputs = [
    pkgs.git
    pkgs.writableTmpDirAsHomeHook
  ];
}).package
