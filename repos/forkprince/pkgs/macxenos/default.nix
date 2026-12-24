{
  stdenvNoCC,
  fetchurl,
  _7zz,
  lib,
}: let
  ver = lib.helper.read ./version.json;
in
  stdenvNoCC.mkDerivation (lib.helper.mkDarwin {
    pname = "macxenos";
    inherit (ver) version;

    src = fetchurl (lib.helper.getSingle ver);

    nativeBuildInputs = [_7zz];

    meta = {
      description = "Unofficial macOS port of Xenia Canary for Xbox 360 games";
      homepage = "https://macxenos.com/";
      license = lib.licenses.bsd3;
      maintainers = with lib.maintainers; [Prinky];
      mainProgram = "macXenos";
      platforms = lib.platforms.darwin;
    };
  })
