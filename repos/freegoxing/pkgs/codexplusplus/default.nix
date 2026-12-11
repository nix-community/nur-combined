{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  wrapGAppsHook3,
  alsa-lib,
  at-spi2-core,
  dbus,
  glib,
  gtk3,
  gdk-pixbuf,
  webkitgtk_4_1,
  libsoup_3,
  openssl,
  z3,
  libayatana-appindicator,
  librsvg,
  gsettings-desktop-schemas,
  xdg-utils,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "codexplusplus";
  version = "2.9.11";

  src = fetchurl {
    url = "https://github.com/BigPizzaV3/CodexPlusPlus/releases/download/v${finalAttrs.version}/CodexPlusPlus-${finalAttrs.version}-linux-amd64.deb";
    hash = "sha256-RuTP/mBdY3MEK15tdQOXPw1T6ZsnDSA0k9SltzPyPHs=";
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    wrapGAppsHook3
  ];
  buildInputs = [
    stdenv.cc.cc.lib
    alsa-lib
    at-spi2-core
    dbus
    glib
    gtk3
    gdk-pixbuf
    webkitgtk_4_1
    libsoup_3
    openssl
    z3
    libayatana-appindicator
    librsvg
    gsettings-desktop-schemas
  ];
  runtimeDependencies = [ libayatana-appindicator ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x "$src" .
    runHook postUnpack
  '';
  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    cp -a usr/. "$out/"
    runHook postInstall
  '';
  preFixup = ''
    gappsWrapperArgs+=(--prefix PATH : "${lib.makeBinPath [ xdg-utils ]}")
  '';

  passthru.updateScript = [ (toString ./update.sh) ];

  meta = {
    description = "Desktop enhancement and management tool for AI coding agents";
    homepage = "https://github.com/BigPizzaV3/CodexPlusPlus";
    changelog = "https://github.com/BigPizzaV3/CodexPlusPlus/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.agpl3Only;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = "codex-plus-plus";
  };
})
