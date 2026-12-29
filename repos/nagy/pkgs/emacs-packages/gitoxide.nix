{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-28
  upstream = builtins.getFlake "github:nagy/emacs-gitoxide/93c5d919d8dc9893159d0f934555deb0d165e143";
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
