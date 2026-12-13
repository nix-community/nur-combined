{
  emacs,
  mkEmacsPackage,
  pkgs,
  evil,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/tired/b7c9156179c9d98a672ee1458c6e870b4bdaa55c";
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
