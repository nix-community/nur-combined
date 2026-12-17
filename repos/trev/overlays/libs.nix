{ }:
# built from final, so callChecks resolves check files against the final package
# set like callPackage, with trev and anything later overlays add
final: prev:
let
  libs = import ../libs {
    system = prev.stdenv.buildPlatform.system;
    pkgs = final;
  };
in
prev // libs
