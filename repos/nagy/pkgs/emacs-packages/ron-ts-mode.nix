{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-13
  upstream = builtins.getFlake "github:nagy/emacs-ron-ts-mode/dc42ab49967293a79b1a0878e42483d1ffd92797";
  # The parser travels with the package and the suite: an individual
  # `tree-sitter-*' derivation is invisible to a batch Emacs.
  grammar = pkgs.emacsPackages.treesit-grammars.with-grammars (grammars: [
    grammars.tree-sitter-ron
  ]);
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "ron-ts-mode";
  lastModifiedDate = upstream.lastModifiedDate;
  packageRequires = [ grammar ];
  buildRequires = [ grammar ];
  tests.byteCompile = true;
}).package
