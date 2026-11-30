{
  lib,
  stdenv,
  fetchurl,
  unzip,
  autoPatchelfHook,
  freetype,
  fontconfig,
  libglvnd,
  alsa-lib,
  libX11,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "tal-chorus-lx";
  version = "1.6.0";

  src = fetchurl {
    url = "https://tal-software.com/downloads/plugins/TAL-Chorus-LX_64_linux.zip";
    hash = "sha256-F2OWyDo/Q9PsCuCxSDwu97lICVJpnMmZ85OZP7p4ag4=";
  };

  nativeBuildInputs = [
    unzip
    autoPatchelfHook
  ];

  buildInputs = [
    freetype
    stdenv.cc.cc.lib
    alsa-lib
  ];

  sourceRoot = ".";
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/vst3 $out/lib/vst $out/lib/clap

    install -Dm755 TAL-Chorus-LX/TAL-Chorus-LX.clap $out/lib/clap
    install -Dm755 TAL-Chorus-LX/libTAL-Chorus-LX.so $out/lib/vst
    cp -r TAL-Chorus-LX/TAL-Chorus-LX.vst3 $out/lib/vst3

    runHook postInstall
  '';

  meta = {
    description = "Juno-60 style chorus effect";
    homepage = "https://tal-software.com/products/tal-chorus-lx";
    platforms = [ "x86_64-linux" ];
    license = lib.licenses.unfree;
  };
})
