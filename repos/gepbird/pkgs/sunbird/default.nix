{
  lib,
  appimageTools,
  fetchurl,
  makeDesktopItem,
}:

let
  pname = "sunbird";
  version = "gef01fa9";
  loader = fetchurl {
    name = "libphoenix-2026.12.04.2002-49ae9ed.so";
    url = "https://web.archive.org/web/20261204212515id_/https://assets.sunbird.tools/plugins/libphoenix-linux-x86_64.so";
    hash = "sha256-QCCnnICezAJvqhYnePQAVzV3ejwpVBQAwBF2z6Up7Ls=";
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
    hash = "sha256-fnaAoyiDIgMgkk+hsIZiS0HeIwP44hjSH4ZyP8kW01k=";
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
