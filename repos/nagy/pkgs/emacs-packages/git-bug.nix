{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-17
  upstream = builtins.getFlake "github:nagy/emacs-git-bug/50edea43fb9d2e3be280997df4d9890a850dbbb7";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "git-bug";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [
    (pkgs.emacsPackages.treesit-grammars.with-grammars (grammars: [
      grammars.tree-sitter-markdown
      grammars.tree-sitter-markdown-inline
    ]))
  ];
  checkInputs = [
    pkgs.git
    pkgs.writableTmpDirAsHomeHook
  ];
  tests.byteCompile = true;
}).package
