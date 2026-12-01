{
  lib,
  appimageTools,
  fetchurl,
  makeDesktopItem,
}:

let
  pname = "sunbird";
  version = "gbd95647";
  loader = fetchurl {
    name = "libphoenix-2026.11.30.1711-a501a6b.so";
    url = "https://web.archive.org/web/20261201100637id_/https://assets.sunbird.tools/plugins/libphoenix-linux-x86_64.so";
    hash = "sha256-qkR8hyVvsokhC6kOocCIrt2gjeI+PyGR/EGU33TWDFQ=";
    curlOpts = "--compressed";
  };
  desktopItem = makeDesktopItem {
    name = pname;
    desktopName = "Sunbird";
    exec = "sunbird %U";
    icon = pname;
    categories = [
      "Network"
      "InstantMessaging"
    ];
  };
in
appimageTools.wrapType2 (finalAttrs: {
  inherit pname version;

  src = fetchurl {
    url = "https://dl.redeem.saarland/desktop/${version}/linux-x64.AppImage";
    hash = "sha256-jEy1dz406NXFEW2OghzMUebBl4Y2cE8hQ2AGNhQrBZw=";
  };

  profile = ''
    export LD_PRELOAD="${finalAttrs.passthru.loader}''${LD_PRELOAD:+:$LD_PRELOAD}"
  '';

  extraInstallCommands = ''
    install -Dm644 ${desktopItem}/share/applications/sunbird.desktop $out/share/applications/sunbird.desktop
    install -Dm644 ${finalAttrs.contents}/com.discord.libdiscord.png $out/share/icons/hicolor/256x256/apps/sunbird.png
  '';

  passthru = {
    inherit loader;
    updateScript = ./update.py;
  };

  meta = {
    description = "Discord Desktop Phoenix with the Sunbird plugin runtime";
    homepage = "https://sunbird.tools/";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "sunbird";
    maintainers = with lib.maintainers; [
      gepbird
    ];
  };
})
