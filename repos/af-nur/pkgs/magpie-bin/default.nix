# Removed: magpie now ships its own flake in yetone/magpie-releases, which
# packages the same signed release assets. Keep the attribute evaluating so
# configurations that still reference it get a migration message instead of an
# "attribute missing" error; the warning is attached to meta so CI can skip the
# package without failing evaluation.
{ lib, stdenv }:
stdenv.mkDerivation {
  pname = "magpie-bin";
  version = "removed";
  dontUnpack = true;
  dontBuild = true;
  installPhase = "mkdir -p $out";

  meta = {
    broken = lib.warn
      "nur-packages: magpie-bin was removed; use the official flake github:yetone/magpie-releases (packages.<system>.magpie) instead"
      true;
    description = "Removed: use the official flake github:yetone/magpie-releases";
    homepage = "https://github.com/yetone/magpie-releases";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
