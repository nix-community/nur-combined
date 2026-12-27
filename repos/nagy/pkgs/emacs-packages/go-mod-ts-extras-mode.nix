{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-27
  upstream = builtins.getFlake "github:nagy/go-mod-ts-extras-mode/31f3ea316d9e8837a24cd1de7a260369f6092879";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "go-mod-ts-extras-mode";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [
    (pkgs.emacsPackages.treesit-grammars.with-grammars (grammars: [
      grammars.tree-sitter-gomod
    ]))
  ];
}).package
