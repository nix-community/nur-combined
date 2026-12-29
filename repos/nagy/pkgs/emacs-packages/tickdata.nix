{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-28
  upstream = builtins.getFlake "github:nagy/libtickdata/3f1fc0487b3aeee377f56856220c8b812cc815cc";
in
(mkEmacsPackage {
  inherit emacs;
  src = upstream.outPath;
  name = "tickdata";
  lastModifiedDate = upstream.lastModifiedDate;
  postPatch = ''
    substituteInPlace tickdata.el \
      --replace-fail "@TICKDATA_MODULE@" \
        "${
          upstream.packages.${pkgs.stdenv.hostPlatform.system}.tickdata-module
        }/lib/libtickdata_module.so"
  '';
}).package
