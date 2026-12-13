{
  copyDesktopItems,
  autoPatchelfHook,
  makeDesktopItem,
  mpv-unwrapped,
  at-spi2-core,
  opencore-amr,
  makeWrapper,
  vo-amrwbenc,
  fontconfig,
  gdk-pixbuf,
  stdenvNoCC,
  json-glib,
  libvorbis,
  alsa-lib,
  fetchurl,
  harfbuzz,
  libepoxy,
  libopus,
  twolame,
  sqlite,
  cairo,
  libGL,
  pango,
  shine,
  speex,
  glib,
  gtk3,
  lame,
  soxr,
  zlib,
  lib,
}: let
  ver = lib.helper.read ./version.json;
in
  stdenvNoCC.mkDerivation rec {
    pname = "videre";
    inherit (ver) version;

    src = fetchurl (lib.helper.getSingle ver);

    buildInputs = [
      mpv-unwrapped
      at-spi2-core
      opencore-amr
      vo-amrwbenc
      fontconfig
      gdk-pixbuf
      json-glib
      libvorbis
      alsa-lib
      harfbuzz
      libepoxy
      libopus
      twolame
      sqlite
      cairo
      libGL
      pango
      shine
      speex
      glib
      gtk3
      lame
      soxr
      zlib
    ];

    nativeBuildInputs = [
      copyDesktopItems
      autoPatchelfHook
      makeWrapper
    ];

    sourceRoot = ".";

    dontBuild = true;

    installPhase = ''
      runHook preInstall

      mkdir -p $out/lib/videre $out/bin
      cp -r ./* $out/lib/videre/
      chmod +x $out/lib/videre/videre

      makeWrapper $out/lib/videre/videre $out/bin/videre \
        --prefix LD_LIBRARY_PATH : "$out/lib/videre/lib:${lib.makeLibraryPath buildInputs}" \
        --prefix XDG_DATA_DIRS : "$out/share:${gtk3}/share:${glib}/share" \
        --set GDK_PIXBUF_MODULE_FILE "${gdk-pixbuf}/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache"

      install -Dm644 $out/lib/videre/data/flutter_assets/assets/icon.svg \
        $out/share/icons/hicolor/scalable/apps/videre.svg

      runHook postInstall
    '';

    desktopItems = [
      (makeDesktopItem {
        name = "videre";
        desktopName = "Videre";
        exec = "videre %U";
        icon = "videre";
        comment = "Privacy-first Invidious client for YouTube";
        categories = ["AudioVideo" "Video"];
        startupWMClass = "com.github.dvbeckwitt.videre";
      })
    ];

    meta = {
      description = "Invidious client for watching, listening to and downloading YouTube content (ForkPrince fork)";
      homepage = "https://github.com/ForkPrince/Videre";
      license = lib.licenses.agpl3Plus;
      maintainers = with lib.maintainers; [Prinky];
      platforms = ["x86_64-linux"];
      mainProgram = "videre";
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  }
