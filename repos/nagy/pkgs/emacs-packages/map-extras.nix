{
  emacs,
  mkEmacsPackage,
  ...
}:
let
  # updated 2026-12-16
  upstream = builtins.getFlake "github:nagy/emacs-map-extras/b40de7b04f80885b9d3c15a9b87312e7595ace4b";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "map-extras";
  lastModifiedDate = upstream.lastModifiedDate;
  buildRequires = [
    emacs.pkgs.ts
    (emacs.pkgs.treesit-grammars.with-grammars (grammars: [
      grammars.tree-sitter-json
    ]))
  ];
  tests.byteCompile = true;
}).package
