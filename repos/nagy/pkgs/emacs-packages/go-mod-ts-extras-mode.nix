{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-02
  upstream = builtins.getFlake "github:nagy/go-mod-ts-extras-mode/c6666521ca8b74b5eb6431eaa56eb1447c9be61e";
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
