{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-11
  upstream = builtins.getFlake "github:nagy/emacs-git-bug/5eb5ebbc8ac4a6172920426aacc7a683a53de60a";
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
