{
  lib,
  stdenv,
  fetchzip,
  autoPatchelfHook,
  copyDesktopItems,
  makeDesktopItem,
  openssl,
  alsa-lib,
  libxkbcommon,
  wayland,
  libGL,
  vulkan-loader,
  webkitgtk_4_1,
  gtk3,
  cairo,
  gdk-pixbuf,
  libsoup_3,
  glib,
  dbus,
}:

let
  runtimeLibs = [
    stdenv.cc.cc.lib
    openssl
    alsa-lib
    webkitgtk_4_1 # libwebkit2gtk-4.1, libjavascriptcoregtk-4.1
    gtk3 # libgtk-3, libgdk-3
    cairo # libcairo
    gdk-pixbuf # libgdk_pixbuf-2.0
    libsoup_3 # libsoup-3.0
    glib # libglib-2.0, libgio-2.0, libgobject-2.0
    dbus # libdbus-1
  ];
in
stdenv.mkDerivation rec {
  pname = "aeri";
  version = "0.5.2";

  src = fetchzip {
    url = "https://github.com/grapedjuice/aeri/releases/download/v${version}/aeri-${version}-linux-x86_64.tar.gz";
    hash = "sha256-0GM3OqcAFB1lBMZeZ83NvcZ5XdHB593xcIi4+pbl6Mk=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    copyDesktopItems
  ];
  buildInputs = runtimeLibs;

  runtimeDependencies = [
    libxkbcommon
    wayland
    libGL
    vulkan-loader
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 ytm-rs $out/bin/aeri
    install -Dm644 ytm-rs.png $out/share/icons/hicolor/256x256/apps/aeri.png
    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "aeri";
      exec = "aeri %U";
      icon = "aeri";
      desktopName = "Aeri";
      genericName = "Music Player";
      comment = "Native YouTube Music client";
      categories = [
        "AudioVideo"
        "Audio"
        "Player"
      ];
      keywords = [
        "youtube"
        "music"
        "player"
      ];
      startupWMClass = "aeri";
      terminal = false;
    })
  ];

  meta = {
    description = "Native YouTube Music client";
    homepage = "https://github.com/grapedjuice/aeri";
    license = lib.licenses.gpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "aeri";
  };
}
