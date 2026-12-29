{
  emacs,
  mkEmacsPackage,
  pkgs,
  evil,
  ...
}:
let
  # updated 2026-12-28
  upstream = builtins.getFlake "github:nagy/tired/6e84df60ed8d734356679297894311a4ed9ad0f3";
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
