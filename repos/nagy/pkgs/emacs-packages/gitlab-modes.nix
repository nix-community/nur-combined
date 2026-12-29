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
  # updated 2026-12-27
  upstream = builtins.getFlake "github:nagy/emacs-gitlab-modes/e8ec3f7a3be2cb9e76ce4dff3d66425efca967c5";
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
