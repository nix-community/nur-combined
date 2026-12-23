{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-22
  upstream = builtins.getFlake "github:nagy/emacs-gitoxide/1e9918d3e1f37e3d97c4c6e88fd5294e7b99cd84";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "gitoxide";
  lastModifiedDate = upstream.lastModifiedDate;
  packageRequires = [
    upstream.packages.${pkgs.stdenv.hostPlatform.system}.gitoxide-module
  ];
  checkInputs = [
    pkgs.git
    pkgs.writableTmpDirAsHomeHook
  ];
  tests.byteCompile = true;
}).package
