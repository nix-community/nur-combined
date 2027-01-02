{
  lib,
  stdenv,
  fetchurl,
  bash,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  alsa-lib,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libGL,
  libnotify,
  libsecret,
  libuuid,
  libX11,
  libxcb,
  libXcomposite,
  libXdamage,
  libXext,
  libXfixes,
  libxkbcommon,
  libXrandr,
  libXScrnSaver,
  libXtst,
  nspr,
  nss,
  pango,
  systemd,
  xdg-utils,
}:

stdenv.mkDerivation {
  pname = "workbuddy";
  version = "5.11.8.45417984";

  src = fetchurl {
    url = "https://download.codebuddy.cn/workbuddy/saas/linux-x64-deb/WorkBuddy-linux-x64-deb-5.11.8.45417984-2cb2a2cb.deb";
    hash = "sha256-kW0ajgjzOwtjdtb+mdMP4+FbpoCgP36+UCN+6NdXaiI=";
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    alsa-lib
    at-spi2-core
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libdrm
    libgbm
    libGL
    libnotify
    libsecret
    libuuid
    libX11
    libxcb
    libXcomposite
    libXdamage
    libXext
    libXfixes
    libxkbcommon
    libXrandr
    libXScrnSaver
    libXtst
    nspr
    nss
    pango
    stdenv.cc.cc.lib
  ];

  runtimeDependencies = [ (lib.getLib systemd) ];

  # Koffi ships a separate musl addon alongside the glibc addon used here.
  autoPatchelfIgnoreMissingDeps = [ "libc.musl-x86_64.so.1" ];

  dontConfigure = true;
  dontBuild = true;

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x "$src" .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/libexec" "$out/bin"
    cp -r opt/WorkBuddy "$out/libexec/workbuddy"
    cp -r usr/share "$out/share"
    chmod 0755 "$out/libexec/workbuddy/chrome-sandbox"

    makeWrapper "$out/libexec/workbuddy/workbuddy" "$out/bin/workbuddy" \
      --set SHELL "${lib.getExe bash}" \
      --set CODEBUDDY_CODE_SHELL bash \
      --prefix PATH : "${
        lib.makeBinPath [
          bash
          xdg-utils
        ]
      }"

    resources="$out/libexec/workbuddy/resources"
    makeWrapper "$resources/runtime/node/bin/node" "$out/bin/workbuddy-cli" \
      --set CODEBUDDY_FORCE_LITE_WB_BUNDLE 1 \
      --prefix PATH : "$resources/runtime/node/bin:${lib.makeBinPath [ xdg-utils ]}" \
      --add-flags "$resources/app.asar.unpacked/cli/bin/codebuddy"

    substituteInPlace "$out/share/applications/workbuddy.desktop" \
      --replace-fail /opt/WorkBuddy/workbuddy "$out/bin/workbuddy"

    runHook postInstall
  '';

  meta = {
    description = "Tencent WorkBuddy AI agent desktop application";
    homepage = "https://www.workbuddy.cn/";
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "workbuddy";
  };
}
