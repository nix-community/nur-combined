{
  emacs,
  mkEmacsPackage,
  ...
}:
let
  # updated 2026-12-07
  upstream = builtins.getFlake "github:nagy/toml-ts-cargo-mode/fada7fa3f630b8ca7f23203988b54cdc5dc55cc9";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "toml-ts-cargo-mode";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [
    (emacs.pkgs.treesit-grammars.with-grammars (grammars: [
      grammars.tree-sitter-toml
    ]))
  ];
}).package
