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
  # updated 2026-12-22
  upstream = builtins.getFlake "github:nagy/emacs-gitlab-modes/98de3acd87b0787dbc6595792ea8532c8efea885";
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
