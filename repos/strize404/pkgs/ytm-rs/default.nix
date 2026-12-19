{ lib, stdenv, fetchzip, fetchurl, autoPatchelfHook, wrapGAppsHook3
, copyDesktopItems, makeDesktopItem
, webkitgtk_4_1, libsoup_3, gtk3, gdk-pixbuf, cairo, pango, atk, harfbuzz
, glib, dbus, openssl, alsa-lib, libayatana-appindicator, libxkbcommon, wayland
}:

let
  runtimeLibs = [
    webkitgtk_4_1 libsoup_3 gtk3 gdk-pixbuf cairo pango atk harfbuzz glib dbus
    openssl alsa-lib libayatana-appindicator libxkbcommon wayland
    stdenv.cc.cc.lib
  ];
in
stdenv.mkDerivation {
  pname = "ytm-rs";
  version = "0.4.2";

  src = fetchzip {
    url = "https://github.com/grapedjuice/ytm-rs/releases/download/v0.4.2/ytm-rs-0.4.2-linux-x86_64.tar.gz";
    hash = "sha256-ze6YO6eklarZQ8QshX95+KU9lBA4nalSLVMxH8Oflik=";
  };

  icon = fetchurl {
    url = "https://raw.githubusercontent.com/grapedjuice/ytm-rs/v0.3.4/assets/icon/icon.png";
    hash = "sha256-IRg7VRlROrU8/WPCQHPY8BbcCd6/xiFTEZ06EdXOJys=";
  };

  nativeBuildInputs = [ autoPatchelfHook wrapGAppsHook3 copyDesktopItems ];
  buildInputs = runtimeLibs;

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  preFixup = ''
    gappsWrapperArgs+=(
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}
    )
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 ytm-rs $out/bin/ytm-rs
    install -Dm644 $icon $out/share/icons/hicolor/256x256/apps/ytm-rs.png
    runHook postInstall
  '';

  postFixup = ''
    substituteInPlace $out/share/applications/ytm-rs.desktop \
      --replace-fail "Exec=ytm-rs" "Exec=$out/bin/ytm-rs"
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "ytm-rs";
      exec = "ytm-rs %U";
      icon = "ytm-rs";
      desktopName = "YT Music";
      genericName = "Music Player";
      comment = "Native YouTube Music client";
      categories = [ "AudioVideo" "Audio" "Player" ];
      keywords = [ "youtube" "music" "player" ];
      startupWMClass = "ytm-rs";
      terminal = false;
    })
  ];

  meta = {
    description = "Native YouTube Music client";
    homepage = "https://github.com/grapedjuice/ytm-rs";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "ytm-rs";
  };
}
