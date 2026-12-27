{
  emacs,
  mkEmacsPackage,
  pkgs,
  evil,
  ...
}:
let
  # updated 2026-12-27
  upstream = builtins.getFlake "github:nagy/tired/6205191b80d16dcbf1d9e55015f90aaa7d853ab2";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "tired";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [
    evil
    (pkgs.emacsPackages.treesit-grammars.with-grammars (grammars: [
      grammars.tree-sitter-rust
      grammars.tree-sitter-go
      grammars.tree-sitter-markdown
      grammars.tree-sitter-markdown-inline
      grammars.tree-sitter-python
      grammars.tree-sitter-toml
    ]))
  ];
  checkInputs = [ pkgs.zstd ];
  tests.byteCompile = true;
}).package
