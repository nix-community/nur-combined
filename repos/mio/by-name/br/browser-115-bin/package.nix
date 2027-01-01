{
  lib,
  stdenv,
  autoPatchelfHook,
  dpkg,
  fetchurl,
  makeBinaryWrapper,
  addDriverRunpath,
  dbus,
  expat,
  glib,
  libidn2,
  alsa-lib,
  atk,
  at-spi2-atk,
  at-spi2-core,
  cairo,
  cups,
  gdk-pixbuf,
  libgbm,
  libdrm,
  libxkbcommon,
  libx11,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxrandr,
  libxcb,
  libxcursor,
  libxi,
  libxrender,
  libxscrnsaver,
  nspr,
  nss,
  pango,
  libglvnd,
  mesa,
  zlib,
  testers,
  path,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "browser-115-bin";
  version = "36.0.1";

  src = fetchurl {
    url = "https://down.115.com/client/115pc/lin/115br_v${finalAttrs.version}.deb";
    hash = "sha256-om+EYltcHKGn9uLrWokyfElif7fwTbG3HifEiQS4jYs=";
  };

  privacy = fetchurl {
    url = "https://115.com/privacy.html";
    hash = "sha256-FjNuhuF19XxQQdgBEQGDcLp7J4Gge0rhjptQ4BGmPSU=";
  };

  copyright = fetchurl {
    url = "https://115.com/copyright.html";
    hash = "sha256-z+JeTV2CNrO2gIn7xLVqqn2x0KVgkF8frwBLxeRTQkU=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
    makeBinaryWrapper
  ];

  buildInputs = [
    dbus
    expat
    glib
    libidn2
    alsa-lib
    atk
    at-spi2-atk
    at-spi2-core
    cairo
    cups
    gdk-pixbuf
    libgbm
    libdrm
    libxkbcommon
    nspr
    nss
    pango
    libglvnd
    mesa
    libx11
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    libxcb
    libxcursor
    libxi
    libxrender
    libxscrnsaver
    zlib
    stdenv.cc.cc.lib
  ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x $src .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    shopt -s nullglob
    for dir in usr opt; do
      if [ -e "$dir" ]; then
        cp -a "$dir" "$out/"
      fi
    done

    if [ -d "$out/usr/local/115Browser" ]; then
      mkdir -p "$out/opt/115"
      mv "$out/usr/local/115Browser" "$out/opt/115/"
      rmdir "$out/usr/local" 2>/dev/null || true
    fi

    if [ -d "$out/usr/share" ]; then
      rmdir "$out/share" 2>/dev/null || true
      mv "$out/usr/share" "$out/share"
      rmdir "$out/usr" 2>/dev/null || true
    fi

    substituteInPlace "$out/share/applications/115Browser.desktop" \
      --replace-fail "Exec=/usr/local/115Browser/115.sh" "Exec=$out/bin/115-browser" \
      --replace-fail "Icon=/usr/local/115Browser/res/115Browser.png" "Icon=$out/opt/115/115Browser/res/115Browser.png"

    cat > "$out/opt/115/115Browser/115.sh" <<EOF
    #!/bin/sh
    exec "$out/bin/115-browser" "\$@"
    EOF
    chmod +x "$out/opt/115/115Browser/115.sh"

    rm -f "$out/opt/115/115Browser/libEGL.so" "$out/opt/115/115Browser/libGLESv2.so"
    rm -f "$out/opt/115/115Browser/libvk_swiftshader.so" "$out/opt/115/115Browser/libvulkan.so.1"
    rm -f "$out/opt/115/115Browser/vk_swiftshader_icd.json"

    mkdir -p "$out/bin"
    makeWrapper "$out/opt/115/115Browser/115Browser" "$out/bin/115-browser" \
      --chdir "$out/opt/115/115Browser" \
      --prefix XDG_DATA_DIRS : "${addDriverRunpath.driverLink}/share" \
      --add-flags "--disable-breakpad" \
      --add-flags "--disable-crashpad" \
      --add-flags "--disable-crash-reporter" \
      --add-flags "--disable-features=Crashpad" \
      --add-flags "--no-sandbox" \
      --add-flags "--ozone-platform-hint=auto"

    install -Dm644 "$privacy" "$out/share/licenses/${finalAttrs.pname}/privacy.html"
    install -Dm644 "$copyright" "$out/share/licenses/${finalAttrs.pname}/copyright.html"

    runHook postInstall
  '';

  # Qt shim libraries are optional, dlopen()'d helpers. Only the shims need
  # these Qt libraries, and the browser falls back when they are absent.
  autoPatchelfIgnoreMissingDeps = [
    "libQt5Core.so.5"
    "libQt5Gui.so.5"
    "libQt5Widgets.so.5"
    "libQt6Core.so.6"
    "libQt6Gui.so.6"
    "libQt6Widgets.so.6"
  ];

  appendRunpaths = [
    "${placeholder "out"}/opt/115/115Browser"
    "${addDriverRunpath.driverLink}/lib"
    "${lib.getLib libglvnd}/lib"
  ];

  dontStrip = true;

  # Package layout, desktop entry and dependency notes follow the AUR
  # package 115-browser-bin (https://aur.archlinux.org/packages/115-browser-bin).
  passthru.tests.nixos = testers.runNixOSTest (
    import ./test.nix {
      browser-115-bin = finalAttrs.finalPackage;
      nixpkgsPath = path;
    }
  );

  meta = {
    description = "115 Browser";
    homepage = "https://115.com/product_browser";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "115-browser";
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
