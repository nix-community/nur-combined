{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-26
  upstream = builtins.getFlake "github:nagy/emacs-gitoxide/d1f1aca0aa9a01dabaacaa2f53613148c8450b8a";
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
