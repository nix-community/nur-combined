{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-24
  upstream = builtins.getFlake "github:nagy/emacs-gitoxide/012c154015edae52db88f1cbe2a11ff380aad572";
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
