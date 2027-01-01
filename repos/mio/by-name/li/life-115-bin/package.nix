{
  lib,
  stdenv,
  autoPatchelfHook,
  dpkg,
  fetchurl,
  makeShellWrapper,
  wrapGAppsHook3,
  gtk3,
  webkitgtk_4_1,
  glib,
  libsecret,
  libnotify,
  libva,
  fontconfig,
  zlib,
  openssl,
  libx11,
  libxext,
  libxrandr,
  libxi,
  libxcursor,
  libxfixes,
  libxrender,
  libxcb,
  libxkbcommon,
  libsm,
  libice,
  libglvnd,
  mesa,
  cairo,
  pango,
  gdk-pixbuf,
  atk,
  at-spi2-atk,
  at-spi2-core,
  testers,
  path,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "life-115-bin";
  version = "37.3.3";

  src = fetchurl {
    url = "https://down.115.com/client/115pc/lin/115Life_${finalAttrs.version}.deb";
    hash = "sha256-FfKqZlrD5FulMM3ucfCoOx4GuYLYSw5F8M95J4VVsVg=";
  };

  # License pages from https://115.com (same URLs and hashes as browser-115-bin).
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
    makeShellWrapper
    wrapGAppsHook3
  ];

  buildInputs = [
    gtk3
    webkitgtk_4_1
    glib
    libsecret
    libnotify
    libva
    fontconfig
    zlib
    openssl
    libx11
    libxext
    libxrandr
    libxi
    libxcursor
    libxfixes
    libxrender
    libxcb
    libxkbcommon
    libsm
    libice
    libglvnd
    mesa
    cairo
    pango
    gdk-pixbuf
    atk
    at-spi2-atk
    at-spi2-core
    stdenv.cc.cc.lib
  ];

  # libcoreclrtraceptprovider.so is an optional event-tracing provider. It
  # wants the old liblttng-ust.so.0, which current lttng-ust no longer ships.
  autoPatchelfIgnoreMissingDeps = [ "liblttng-ust.so.0" ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x $src .
    runHook postUnpack
  '';

  # Package layout, desktop entry and dependency notes are based on the AUR
  # package 115-life-bin (https://aur.archlinux.org/packages/115-life-bin).
  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share"
    cp -a opt "$out/"
    cp -a usr/share/. "$out/share/"

    # The bundled ICU libraries have no SONAME symlinks.
    ln -s libicuuc.so.72.1.0.3 "$out/opt/115life/libicuuc.so.72"
    ln -s libicui18n.so.72.1.0.3 "$out/opt/115life/libicui18n.so.72"
    ln -s libicudata.so.72.1.0.3 "$out/opt/115life/libicudata.so.72"

    substituteInPlace "$out/share/applications/life115.desktop" \
      --replace-fail 'Exec="/opt/115life/Life115" %U' "Exec=$out/bin/115-life %U"

    mkdir -p "$out/bin"
    makeShellWrapper "$out/opt/115life/Life115" "$out/bin/115-life" \
      --prefix LD_LIBRARY_PATH : "$out/opt/115life"

    install -Dm644 "$privacy" "$out/share/licenses/${finalAttrs.pname}/privacy.html"
    install -Dm644 "$copyright" "$out/share/licenses/${finalAttrs.pname}/copyright.html"

    runHook postInstall
  '';

  appendRunpaths = [
    "${placeholder "out"}/opt/115life"
    "${lib.makeLibraryPath finalAttrs.buildInputs}"
  ];

  dontStrip = true;

  passthru.tests.nixos = testers.runNixOSTest (
    import ./test.nix {
      life-115-bin = finalAttrs.finalPackage;
      nixpkgsPath = path;
    }
  );

  meta = {
    description = "115 Life desktop cloud client";
    longDescription = ''
      115生活 (115 Life) desktop client. Self-contained .NET runtime, with
      WebKitGTK, libsecret and libnotify from the system.
    '';
    homepage = "https://115.com";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "115-life";
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
