{
  emacs,
  mkEmacsPackage,
  evil,
  ...
}:
let
  # updated 2026-12-29
  upstream = builtins.getFlake "github:nagy/emacs-units-diff/8da5971a69f0da7bfb6e5c8607d087e2581c69a1";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "units-diff";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [
    evil
    (emacs.pkgs.treesit-grammars.with-grammars (grammars: [
      grammars.tree-sitter-rust
      grammars.tree-sitter-elisp
      grammars.tree-sitter-toml
    ]))
  ];
}).package
