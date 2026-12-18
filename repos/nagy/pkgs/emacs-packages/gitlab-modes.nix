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
  # updated 2026-12-17
  upstream = builtins.getFlake "github:nagy/emacs-gitlab-modes/16338067aa7a9da8e00f9caa2c7ad8365635afa2";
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
