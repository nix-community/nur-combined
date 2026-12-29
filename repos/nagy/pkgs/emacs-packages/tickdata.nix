{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-29
  upstream = builtins.getFlake "github:nagy/libtickdata/7ff919f5506213fb537c88ff08f3a8e796adbb89";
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
