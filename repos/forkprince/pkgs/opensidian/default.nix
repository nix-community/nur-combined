{
  stdenvNoCC,
  fetchurl,
  unzip,
  lib,
}: let
  ver = lib.helper.read ./version.json;

  pname = "opensidian";
  src = fetchurl (lib.helper.getPlatform stdenvNoCC.hostPlatform.system ver);
  inherit (ver) version;

  meta = {
    description = "Privacy-first, open-source markdown knowledge management app";
    homepage = "https://github.com/jpzk/opensidian";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [Prinky];
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    mainProgram = pname;
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
  };
in
  if stdenvNoCC.hostPlatform.isDarwin
  then
    stdenvNoCC.mkDerivation (lib.helper.mkDarwin {
      inherit pname version src meta;

      nativeBuildInputs = [unzip];
    })
  else
    lib.helper.mkAppImage rec {
      inherit pname version src meta;

      desktopId = "dev.koto.opensidian";
      desktopName = "Opensidian";
      categories = ["Utility" "TextEditor"];
      icon = desktopId;
      startupWMClass = desktopId;
    }
