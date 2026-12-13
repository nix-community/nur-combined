{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/emacs-ron-ts-mode/29b0b51b92cf70cf89305892d72d262856e2159f";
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
