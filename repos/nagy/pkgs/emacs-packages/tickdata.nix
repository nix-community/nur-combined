{
  emacs,
  mkEmacsPackage,
  pkgs,
  ...
}:
let
  # updated 2026-12-26
  upstream = builtins.getFlake "github:nagy/libtickdata/c49acbc74373293e7c34c362f289de7791afdba6";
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
