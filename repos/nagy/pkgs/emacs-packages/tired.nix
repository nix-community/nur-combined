{
  emacs,
  mkEmacsPackage,
  pkgs,
  evil,
  ...
}:
let
  # updated 2026-12-23
  upstream = builtins.getFlake "github:nagy/tired/b8e48a432a022a8828d05b634265a84cd7ec301e";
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
