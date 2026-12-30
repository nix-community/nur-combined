{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  wrapGAppsHook3,
  alsa-lib,
  webkitgtk_4_1,
  gtk3,
  cairo,
  gdk-pixbuf,
  libsoup_3,
  glib,
  glib-networking,
  dbus,
  libxkbcommon,
  wayland,
  libGL,
  vulkan-loader,
  pipewire,
  lilv,
}:

stdenv.mkDerivation rec {
  pname = "synkopa";
  version = "0.9.71";

  src = fetchurl {
    url = "https://github.com/miskibin/synkopa/releases/download/v${version}/Synkopa_${version}_amd64.deb";
    hash = "sha256-iX40BOvk0a+QRja+W+iZTeMEN44lgWd6EDybVac/f/s=";
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    wrapGAppsHook3
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    alsa-lib
    webkitgtk_4_1
    gtk3
    cairo
    gdk-pixbuf
    libsoup_3
    glib
    glib-networking # TLS for in-app downloads
    dbus
  ];

  # Loaded with dlopen, so autoPatchelf can't detect them
  runtimeDependencies = [
    libxkbcommon
    wayland
    libGL
    vulkan-loader
    pipewire.jack # JACK
    lilv # LV2 plugins
  ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb --fsys-tarfile $src | tar -x --no-same-owner --no-same-permissions
    runHook postUnpack
  '';

  dontConfigure = true;
  dontBuild = true;

  # Keeps the usr/bin + usr/lib layout that Tauri uses to find its resources
  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r usr/. $out/
    if [ ! -x $out/bin/wave-app ]; then
      echo "Expected bin/wave-app, found:"; ls $out/bin
      exit 1
    fi
    runHook postInstall
  '';

  meta = {
    description = "Open-source DAW with an FL Studio workflow";
    homepage = "https://github.com/miskibin/synkopa";
    license = lib.licenses.agpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "wave-app";
  };
}
