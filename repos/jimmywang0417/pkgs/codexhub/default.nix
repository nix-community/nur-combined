{
  appimageTools,
  autoPatchelfHook,
  cairo,
  desktop-file-utils,
  fetchurl,
  gdk-pixbuf,
  glib,
  glib-networking,
  gtk3,
  jbigkit,
  lib,
  libdeflate,
  libjpeg8,
  libpng,
  libwebp,
  libx11,
  libxkbcommon,
  pango,
  stdenv,
  wayland,
  wrapGAppsHook3,
  xz,
  zlib,
  zstd,
}:
let
  pname = "codexhub";
  version = "0.4.31";
  src = fetchurl {
    url = "https://github.com/happy-loki/codexhub/releases/download/v${version}/CodexHub.Linux.x86_64.AppImage";
    hash = "sha256-ATvort+kaFXfnFBUYsEg2vdqsMDASsVE4LQBDs1TZzI=";
  };
  contents = appimageTools.extract { inherit pname version src; };
in
stdenv.mkDerivation {
  inherit pname version;
  src = contents;
  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  nativeBuildInputs = [
    autoPatchelfHook
    desktop-file-utils
    wrapGAppsHook3
  ];
  buildInputs = [
    cairo
    gdk-pixbuf
    glib
    glib-networking
    gtk3
    jbigkit
    libdeflate
    libjpeg8
    libpng
    libwebp
    libx11
    libxkbcommon
    pango
    stdenv.cc.cc.lib
    wayland
    xz
    zlib
    zstd
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 "$src/usr/bin/codexhub" "$out/bin/codexhub"
    # The executable still imports LIBTIFF_4.0 from libtiff.so.5.
    # Nixpkgs provides .so.6. Keep only this private ABI and its license.
    install -Dm755 "$src/usr/lib/libtiff.so.5" "$out/lib/codexhub/libtiff.so.5"
    install -Dm644 "$src/usr/share/doc/libtiff5/copyright" "$out/share/doc/codexhub/libtiff5-copyright"

    desktop="$out/share/applications/codexhub.desktop"
    install -Dm644 "$src/codexhub.desktop" "$desktop"
    substituteInPlace "$desktop" \
      --replace-fail 'Categories=Development;Utility;' 'Categories=Development;'
    desktop-file-validate "$desktop"
    grep -Fx 'Exec=codexhub' "$desktop"
    grep -Fx 'Icon=codexhub' "$desktop"
    grep -Fx 'X-AppImage-Version=${version}' "$desktop"
    icon=share/icons/hicolor/256x256/apps/codexhub.png
    install -Dm644 "$src/usr/$icon" "$out/$icon"
    runHook postInstall
  '';

  preFixup = ''
    addAutoPatchelfSearchPath "$out/lib/codexhub"
    # Preserve AppRun's workaround for wxWidgets crashes on Wayland.
    gappsWrapperArgs+=(--set-default GDK_BACKEND x11)
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    "$out/bin/codexhub" --help | grep -F 'codexhub [--config PATH] gui'
    runHook postInstallCheck
  '';

  meta = {
    description = "Desktop bridge for controlling Codex from Feishu, WeChat and Telegram";
    homepage = "https://github.com/happy-loki/codexhub";
    license = lib.licenses.asl20;
    mainProgram = "codexhub";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
