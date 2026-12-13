{
  gsettings-desktop-schemas,
  hicolor-icon-theme,
  autoPatchelfHook,
  copyDesktopItems,
  shared-mime-info,
  makeDesktopItem,
  wrapGAppsHook3,
  webkitgtk_4_1,
  gcc-unwrapped,
  mpv-unwrapped,
  makeWrapper,
  stdenvNoCC,
  fontconfig,
  gdk-pixbuf,
  libsoup_3,
  libsecret,
  fetchurl,
  harfbuzz,
  libepoxy,
  cairo,
  pango,
  glib,
  gtk3,
  zlib,
  lib,
}: let
  ver = lib.helper.read ./version.json;
in
  stdenvNoCC.mkDerivation rec {
    pname = "frosty";
    inherit (ver) version;

    src = fetchurl (lib.helper.getSingle ver);

    nativeBuildInputs = [
      autoPatchelfHook
      copyDesktopItems
      wrapGAppsHook3
      makeWrapper
    ];

    buildInputs = [
      gsettings-desktop-schemas
      hicolor-icon-theme
      gcc-unwrapped.lib
      shared-mime-info
      webkitgtk_4_1
      mpv-unwrapped
      fontconfig
      gdk-pixbuf
      libsoup_3
      libsecret
      harfbuzz
      libepoxy
      cairo
      pango
      glib
      gtk3
      zlib
    ];

    sourceRoot = ".";
    dontBuild = true;
    dontConfigure = true;
    dontStrip = true;
    dontWrapGApps = true;

    autoPatchelfIgnoreMissingDeps = ["libjvm.so"];

    installPhase = ''
      runHook preInstall

      mkdir -p $out/lib/frosty $out/bin
      cp -r bundle/. $out/lib/frosty/

      install -Dm644 ${./frosty.png} $out/share/icons/hicolor/512x512/apps/frosty.png

      runHook postInstall
    '';

    preFixup = ''
      makeWrapper $out/lib/frosty/frosty $out/bin/frosty \
        "''${gappsWrapperArgs[@]}" \
        --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath buildInputs}
    '';

    desktopItems = [
      (makeDesktopItem {
        name = "frosty";
        desktopName = "Frosty";
        genericName = "Twitch client";
        comment = "A Twitch client with chat and stream playback";
        exec = "frosty %U";
        icon = "frosty";
        categories = [
          "AudioVideo"
          "Video"
          "Network"
        ];
        startupWMClass = "com.forkprince.frosty";
        terminal = false;
      })
    ];

    meta = {
      description = "Twitch client for Linux desktop (ForkPrince fork)";
      homepage = "https://frostyapp.io";
      license = lib.licenses.agpl3Plus;
      platforms = ["x86_64-linux"];
      maintainers = with lib.maintainers; [Prinky];
      mainProgram = "frosty";
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  }
