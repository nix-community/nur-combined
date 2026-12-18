{
  emacs,
  mkEmacsPackage,
  pkgs,
  evil,
  ...
}:
let
  # updated 2026-12-18
  upstream = builtins.getFlake "github:nagy/tired/8268fe58b277a409991f324327e0205c8051133d";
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
