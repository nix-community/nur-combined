{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-15
  upstream = builtins.getFlake "github:nagy/emacs-pictl/6ddb8177a0baebf4b0b0a2a613c872cf424d77ac";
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
