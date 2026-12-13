{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/toml-ts-cargo-mode/ce8e40ee38be540fa73f747329ad42bf4a2f1861";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "toml-ts-cargo-mode";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [
    (pkgs.emacsPackages.treesit-grammars.with-grammars (grammars: [
      grammars.tree-sitter-toml
    ]))
  ];
}).package
