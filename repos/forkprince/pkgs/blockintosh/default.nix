{
  stdenvNoCC,
  fetchurl,
  unzip,
  lib,
}: let
  ver = lib.helper.read ./version.json;
in
  stdenvNoCC.mkDerivation (lib.helper.mkDarwin {
    pname = "blockintosh";
    inherit (ver) version;

    src = fetchurl (lib.helper.getSingle ver);

    nativeBuildInputs = [unzip];

    meta = {
      description = "Native macOS launcher for Minecraft Bedrock Edition";
      homepage = "https://blockintosh.multision.dev/";
      license = lib.licenses.agpl3Plus;
      platforms = lib.platforms.darwin;
      mainProgram = "blockintosh";
      maintainers = with lib.maintainers; [Prinky];
    };
  })
