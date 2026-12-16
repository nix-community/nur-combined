{
  autoPatchelfHook,
  glib-networking,
  llvmPackages_22,
  vulkan-loader,
  webkitgtk_6_0,
  kdePackages,
  makeWrapper,
  fontconfig,
  gdk-pixbuf,
  stdenvNoCC,
  libsecret,
  libsoup_3,
  fetchurl,
  ffmpeg_8,
  sdl3-ttf,
  utf8proc,
  libyaml,
  minizip,
  openssl,
  libpng,
  pango,
  curl,
  dpkg,
  glib,
  gtk4,
  sdl3,
  zlib,
  lib,
  qt6,
}: let
  ver = lib.helper.read ./version.json;
in
  stdenvNoCC.mkDerivation rec {
    pname = "nightcap-mac";
    inherit (ver) version;

    src = fetchurl (lib.helper.getSingle ver);

    nativeBuildInputs = [
      autoPatchelfHook
      makeWrapper
      dpkg
    ];

    buildInputs = [
      kdePackages.kwindowsystem
      llvmPackages_22.libllvm
      kdePackages.kirigami
      qt6.qtdeclarative
      vulkan-loader
      webkitgtk_6_0
      qt6.qtwayland
      fontconfig
      gdk-pixbuf
      qt6.qtbase
      libsecret
      libsoup_3
      qt6.qtsvg
      ffmpeg_8
      sdl3-ttf
      utf8proc
      libyaml
      minizip
      openssl
      libpng
      pango
      curl
      glib
      gtk4
      sdl3
      zlib
    ];

    sourceRoot = ".";

    dontWrapQtApps = true;

    autoPatchelfIgnoreMissingDeps = ["libyaml-0.so.2"];

    appendRunpaths = ["${libyaml}/lib"];

    unpackPhase = ''
      runHook preUnpack
      dpkg-deb -x $src .
      runHook postUnpack
    '';

    installPhase = ''
      runHook preInstall

      mkdir -p $out
      cp -r usr/* $out/

      substituteInPlace $out/share/applications/io.github.CoderDayton.nightcap-mac.desktop \
        --replace-fail "Exec=nightcap" "Exec=$out/bin/nightcap"

      runHook postInstall
    '';

    postFixup = ''
      for bin in \
        "$out"/bin/nightcap \
        "$out"/bin/nightcap-updater \
        "$out"/lib/nightcap/nightcap_launcher \
        "$out"/lib/nightcap/nightcap_webview_helper; do
        [ -f "$bin" ] && [ -x "$bin" ] || continue
        wrapProgram "$bin" \
          --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath buildInputs}" \
          --prefix GIO_EXTRA_MODULES : "${glib-networking}/lib/gio/modules" \
          --prefix QT_PLUGIN_PATH : "${qt6.qtbase}/lib/qt-6/plugins:${qt6.qtwayland}/lib/qt-6/plugins" \
          --prefix QML2_IMPORT_PATH : "${qt6.qtdeclarative}/lib/qt-6/qml:${kdePackages.kirigami}/lib/qt-6/qml:${kdePackages.qqc2-desktop-style}/lib/qt-6/qml"
      done
    '';

    meta = {
      description = "Runs Roblox's macOS client on Linux";
      homepage = "https://github.com/CoderDayton/nightcap-mac";
      license = lib.licenses.asl20;
      maintainers = with lib.maintainers; [Prinky];
      platforms = ["x86_64-linux"];
      mainProgram = "nightcap";
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  }
