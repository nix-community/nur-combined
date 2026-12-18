{
  stdenvNoCC,
  fetchurl,
  unzip,
  lib,
}: let
  ver = lib.helper.read ./version.json;
in
  stdenvNoCC.mkDerivation (lib.helper.mkDarwin {
    pname = "alloy";
    inherit (ver) version;

    src = fetchurl (lib.helper.getSingle ver);

    nativeBuildInputs = [unzip];

    meta = {
      description = "Run Windows games on your Mac";
      homepage = "https://flake.co.in/alloy/";
      maintainers = with lib.maintainers; [Prinky];
      license = lib.licenses.gpl3Only;
    };
  })
