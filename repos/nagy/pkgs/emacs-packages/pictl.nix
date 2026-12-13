{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  upstream = builtins.getFlake "github:nagy/emacs-pictl/9118d19aaad4944fa5b7209770ca96e762702d49";
  # `pictl-show-event' prints payloads in `json-ts-mode', whose suite needs
  # the parser.  An individual `tree-sitter-*' derivation is invisible to a
  # batch Emacs.
  grammar = pkgs.emacsPackages.treesit-grammars.with-grammars (grammars: [
    grammars.tree-sitter-json
  ]);
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "pictl";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [ grammar ];
}).package
