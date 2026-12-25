{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-24
  upstream = builtins.getFlake "github:nagy/libtickdata/29900d2afc0bfe8718b53e9bbfe353e8e747e173";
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
