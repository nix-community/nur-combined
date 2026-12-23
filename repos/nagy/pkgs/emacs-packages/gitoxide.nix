{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-23
  upstream = builtins.getFlake "github:nagy/emacs-gitoxide/0d2d0904b25412f5d1ff1cf39b3ebba488adb463";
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
