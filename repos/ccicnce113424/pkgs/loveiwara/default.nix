{
  lib,
  stdenv,
  sources,
  version,
  makeDesktopItem,
  copyDesktopItems,
  autoPatchelfHook,
  wrapGAppsHook3,
  unzip,
  gtk3,
  glib,
  pango,
  cairo,
  gdk-pixbuf,
  at-spi2-core,
  harfbuzz,
  zlib,
  libepoxy,
  wayland,
  fontconfig,
  libsecret,
  libnotify,
  mpv-unwrapped,
  alsa-lib,
  libva,
}:
stdenv.mkDerivation (finalAttrs: {
  inherit (sources) pname src;
  inherit version;

  passthru.updateScript = null; # versions are tracked by nvfetcher

  nativeBuildInputs = [
    copyDesktopItems
    autoPatchelfHook
    wrapGAppsHook3
    unzip
  ];

  buildInputs = [
    gtk3
    glib
    pango
    cairo
    gdk-pixbuf
    at-spi2-core
    harfbuzz
    zlib
    libepoxy
    wayland
    fontconfig
    libsecret
    libnotify
    mpv-unwrapped
    alsa-lib
    libva
    # the bundled Flutter engine / frame-interp libraries link libstdc++ and libgcc_s
    stdenv.cc.cc.lib
  ];

  # The release asset is a zip wrapping the actual tarball.
  unpackPhase = ''
    runHook preUnpack

    unzip -q "$src"
    tar xzf "i_iwara-linux-${version}.tar.gz"

    runHook postUnpack
  '';

  sourceRoot = "bundle";

  # Upstream's libdartjni.so links a JDK at a hardcoded /usr/lib/jvm path. It is
  # not referenced by NativeAssetsManifest.json, so don't pull in a JDK for it.
  autoPatchelfIgnoreMissingDeps = [ "libjvm.so" ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/lib
    cp -r . $out/lib/loveiwara
    mkdir -p $out/bin
    ln -s $out/lib/loveiwara/i_iwara $out/bin/i_iwara

    install -Dm644 data/flutter_assets/assets/icon/launcher_icon_v2.png \
      $out/share/icons/hicolor/1024x1024/apps/loveiwara.png

    runHook postInstall
  '';

  # The sqlite3 Dart package opens `libsqlite3.so` with dlopen(), which does
  # not consult the executable's RUNPATH; point LD_LIBRARY_PATH at the bundle.
  preFixup = ''
    gappsWrapperArgs+=(--prefix LD_LIBRARY_PATH : "$out/lib/loveiwara/lib")
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "loveiwara";
      desktopName = "LoveIwara";
      genericName = "Love Iwara";
      exec = "i_iwara %u";
      comment = finalAttrs.meta.description;
      terminal = false;
      categories = [
        "AudioVideo"
        "Video"
      ];
      keywords = [
        "Flutter"
        "share"
        "images"
      ];
      icon = "loveiwara";
      startupWMClass = "i_iwara";
    })
  ];

  strictDeps = true;
  __structuredAttrs = true;

  meta = {
    description = "Unofficial Iwara app";
    homepage = "https://github.com/FoxSensei001/LoveIwara";
    mainProgram = "i_iwara";
    license =
      with lib.licenses;
      AND [
        mit
        lgpl21Plus
      ];
    maintainers = with lib.maintainers; [ ccicnce113424 ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = lib.platforms.linux;
  };
})
