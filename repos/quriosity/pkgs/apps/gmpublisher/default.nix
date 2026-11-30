{ lib
, stdenv
, fetchurl
, makeDesktopItem
, makeWrapper
, autoPatchelfHook
, wrapGAppsHook3
, unzip
, alsa-lib
, at-spi2-atk
, at-spi2-core
, atk
, cairo
, cups
, dbus
, enchant
, expat
, fontconfig
, freetype
, gdk-pixbuf
, glib
, gtk3
, harfbuzz
, hyphen
, libappindicator-gtk3
, libdrm
, libepoxy
, libgcrypt
, libgpg-error
, libjpeg
, libjxl
, libsecret
, libsoup_3
, libtasn1
, libwebp
, libxml2
, libxslt
, lcms2
, libseccomp
, pango
, sqlite
, wayland
, xz
, zlib
, webkitgtk_4_1
, gst_all_1
}:

let
  pname = "gmpublisher";
  version = "3.0.0";

  src = fetchurl {
    url = "https://github.com/WilliamVenner/gmpublisher/releases/download/${version}/gmpublisher_linux64.zip";
    hash = "sha256-d65Sbg8u4SkUMX8TYpwWrgl67WtbB77NW1QviL7vdAo=";
  };

  icon = fetchurl {
    url = "https://raw.githubusercontent.com/WilliamVenner/gmpublisher/${version}/src-tauri/icons/128x128.png";
    hash = "sha256-Xp+2Z8pQlQE5IZcMWLU/mE9LoINu32t4h24DhhtfQmU=";
  };

  license = fetchurl {
    url = "https://raw.githubusercontent.com/WilliamVenner/gmpublisher/${version}/LICENSE";
    hash = "sha256-0b/Hp0mVCSS9XSfe5hCsiTP5a63BSndL55bphrnc06o=";
  };

  desktopItem = makeDesktopItem {
    name = pname;
    exec = pname;
    icon = pname;
    desktopName = "gmpublisher";
    comment = "Workshop publishing utility for Garry's Mod";
    categories = [ "Utility" "Game" ];
  };
in
stdenv.mkDerivation {
  inherit pname version src;
  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    wrapGAppsHook3
    unzip
  ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    enchant
    expat
    fontconfig
    freetype
    gdk-pixbuf
    glib
    gtk3
    harfbuzz
    hyphen
    libappindicator-gtk3
    libdrm
    libepoxy
    libgcrypt
    libgpg-error
    libjpeg
    libjxl
    libsecret
    libsoup_3
    libtasn1
    libwebp
    libxml2
    libxslt
    lcms2
    libseccomp
    pango
    sqlite
    stdenv.cc.cc.lib
    wayland
    xz
    zlib
    webkitgtk_4_1
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gst_all_1.gst-plugins-bad
    gst_all_1.gst-libav
  ];

  installPhase = ''
    runHook preInstall

    install -d $out/lib/${pname} $out/bin
    unzip -q ${src} -d $out/lib/${pname}
    chmod 755 $out/lib/${pname}/gmpublisher
    rm $out/lib/${pname}/libwebkit2gtk-4.1.so.0 \
      $out/lib/${pname}/libjavascriptcoregtk-4.1.so.0

    makeWrapper $out/lib/${pname}/gmpublisher $out/bin/${pname} \
      --prefix LD_LIBRARY_PATH : $out/lib/${pname} \
      --prefix GST_PLUGIN_SYSTEM_PATH_1_0 : ${lib.makeSearchPath "lib/gstreamer-1.0" [
        gst_all_1.gst-plugins-base
        gst_all_1.gst-plugins-good
        gst_all_1.gst-plugins-bad
        gst_all_1.gst-libav
      ]}

    install -Dm644 ${icon} $out/share/icons/hicolor/128x128/apps/${pname}.png
    install -Dm644 ${license} $out/share/licenses/${pname}/LICENSE
    install -Dm644 ${desktopItem}/share/applications/${pname}.desktop \
      $out/share/applications/${pname}.desktop

    runHook postInstall
  '';

  meta = with lib; {
    description = "Workshop publishing utility for Garry's Mod";
    homepage = "https://github.com/WilliamVenner/gmpublisher";
    license = licenses.gpl3Only;
    sourceProvenance = [ sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = pname;
  };
}
