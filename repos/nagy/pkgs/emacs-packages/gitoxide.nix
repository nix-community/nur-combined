{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-19
  upstream = builtins.getFlake "github:nagy/emacs-gitoxide/f85ceafb5850ef2553d456b16a42df213b6e1229";
  upstreamPackage = upstream.packages.${pkgs.stdenv.hostPlatform.system}.gitoxide;
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "gitoxide";
  lastModifiedDate = upstream.lastModifiedDate;
  postPatch = upstreamPackage.postPatch;
  checkInputs = [
    pkgs.git
    pkgs.writableTmpDirAsHomeHook
  ];
  tests.byteCompile = true;
}).package
