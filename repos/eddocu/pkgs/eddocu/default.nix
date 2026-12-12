# Eddocu for Nix: the official Debian package from eddocu.com as it is, its programs patched to find their
# libraries in the store. Nothing is built from source; the app is proprietary (unfree).
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  wrapGAppsHook3,
  addDriverRunpath,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  fontconfig,
  freetype,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libGL,
  libjpeg8,
  libpng,
  libxkbcommon,
  nspr,
  nss,
  pango,
  systemd,
  vulkan-loader,
  xdg-utils,
  zlib,
  # nixpkgs 26.05 moved the X libraries out of `xorg`: the new names where they exist, the old ones before.
  xorg ? null,
  libx11 ? xorg.libX11,
  libxcb ? xorg.libxcb,
  libxcomposite ? xorg.libXcomposite,
  libxdamage ? xorg.libXdamage,
  libxext ? xorg.libXext,
  libxfixes ? xorg.libXfixes,
  libxrandr ? xorg.libXrandr,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "eddocu";
  version = "1.3.32";

  src = fetchurl {
    url = "https://eddocu.com/download/files/eddocu_${finalAttrs.version}_amd64.deb";
    hash = "sha256-YlB/vnKfZo3dOjM+CZMBWlF3eSXtiZF3N5gTBH8NZFI=";
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
    wrapGAppsHook3
  ];
  dontWrapGApps = true;

  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    cairo
    cups
    dbus
    expat
    fontconfig
    freetype
    glib
    gtk3
    libdrm
    libgbm
    libjpeg8
    libpng
    libxkbcommon
    nspr
    nss
    pango
    (lib.getLib stdenv.cc.cc)
    (lib.getLib systemd)
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    zlib
  ];

  # Chromium opens these itself (dlopen): GL and its drivers, udev for devices.
  runtimeDependencies = [
    (lib.getLib systemd)
    libGL
    vulkan-loader
  ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb --fsys-tarfile $src | tar -x --no-same-owner --no-same-permissions
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    cp -r opt usr/share $out/
    # Ubuntu's AppArmor profile, and the setuid sandbox helper the store can't hold: without it the app runs
    # Chromium unsandboxed (window.rs run_cef), as from any unpackaged copy.
    rm -rf $out/opt/eddocu/apparmor $out/opt/eddocu/chrome-sandbox
    substituteInPlace $out/share/applications/eddocu.desktop \
      --replace-fail 'Exec=/opt/eddocu/eddocu' 'Exec=eddocu'
    runHook postInstall
  '';

  postFixup = ''
    makeWrapper $out/opt/eddocu/eddocu $out/bin/eddocu \
      "''${gappsWrapperArgs[@]}" \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libGL vulkan-loader ]}:${addDriverRunpath.driverLink}/lib \
      --prefix PATH : ${lib.makeBinPath [ xdg-utils ]}
  '';

  meta = {
    description = "Edit PDF, Word and PowerPoint documents, offline included";
    homepage = "https://eddocu.com";
    downloadPage = "https://eddocu.com/download";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "eddocu";
  };
})
