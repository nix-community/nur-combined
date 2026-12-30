{
  lib,
  stdenv,
  fetchurl,
  makeDesktopItem,
  autoPatchelfHook,
  makeWrapper,
  alsa-lib,
  file,
  fontconfig,
  freetype,
  libglvnd,
  libpulseaudio,
  libx11,
  libxext,
  libxi,
  libxrender,
  libxtst,
  libxrandr,
  libxinerama,
  zlib,
  openjdk,
}:

stdenv.mkDerivation rec {
  pname = "audio-relay";
  version = "0.27.5";

  src = fetchurl {
    url = "https://dl.audiorelay.net/setups/linux/audiorelay-${version}.tar.gz";
    sha256 = "1iz8z3nz8jxdp57ksy466a1gwk5w3vibd9w1g2zyf8dxlhwl31f4";
  };
  sourceRoot = ".";

  desktopItem = makeDesktopItem {
    name = "AudioRelay";
    exec = "audio-relay";
    genericName = "AudioRelay audio bridge";
    comment = "AudioRelay sound server/player";
    categories = [
      "Network"
      "Audio"
    ];
    desktopName = "AudioRelay";
    mimeTypes = [ ];
    icon = "audiorelay";
  };

  installPhase = ''
    mkdir -p $out/share/icons/hicolor/512x512/apps
    ln -sf AudioRelay bin/audio-relay
    cp -rp bin lib $out/
    cp lib/AudioRelay.png $out/share/icons/hicolor/512x512/apps/audiorelay.png
    cp -r ${desktopItem}/share/applications $out/share
    cp $out/lib/app/AudioRelay.cfg $out/lib/app/.AudioRelay-wrapped.cfg
  '';

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    alsa-lib
    file
    fontconfig.lib
    freetype
    libglvnd
    libpulseaudio
    stdenv.cc.cc.lib
    libx11
    libxext
    libxi
    libxrender
    libxtst
    libxrandr
    libxinerama
    zlib
    openjdk
  ];

  dontAutoPatchelf = true;

  autoPatchelfIgnoreMissingDeps = [
    "libjava.so"
    "libjli.so"
    "libjvm.so"
    "libverify.so"
    "libnet.so"
    "libnio.so"
    "libawt.so"
    "libawt_xawt.so"
  ];

  postFixup = ''
    autoPatchelf \
      $out/bin \
      $out/lib/runtime/lib/jexec \
      $out/lib/runtime/lib/jspawnhelper \
      $(find "$out/lib/runtime/lib" -type f -name 'lib*.so' -a -not -name 'libj*.so')
    wrapProgram $out/bin/AudioRelay \
      --prefix LD_LIBRARY_PATH : $out/lib/runtime/lib/ \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath buildInputs}
  '';

  meta = with lib; {
    description = "An application to stream audio between devices";
    homepage = "https://audiorelay.net";
    license = licenses.unfree;
    platforms = [ "x86_64-linux" ];
    maintainers = [ ];
  };
}
