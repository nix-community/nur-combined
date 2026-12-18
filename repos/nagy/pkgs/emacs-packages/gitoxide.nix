{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-18
  upstream = builtins.getFlake "github:nagy/emacs-gitoxide/13c72c139211092429ca0afea3b3117f7a94c89d";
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
