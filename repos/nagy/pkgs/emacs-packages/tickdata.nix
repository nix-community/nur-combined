{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-25
  upstream = builtins.getFlake "github:nagy/libtickdata/d19f806397f6f10f458e6d4fe8741c727fab7834";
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
