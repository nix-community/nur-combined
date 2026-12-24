{
  lib,
  mkCutefishDerivation,
  cutefish-toolkit,
  ffmpeg,
  icu,
  libpng,
  mpv,
}:

mkCutefishDerivation {
  pname = "cutefish-video-player";

  patches = [ ./mpv-header-without-pkgconfig.patch ];

  extraBuildInputs = [
    cutefish-toolkit
    ffmpeg
    icu
    libpng
    mpv
  ];

  # libmpv is dlopened by SONAME the first time a file is played.
  postFixup = ''
    patchelf --add-rpath ${lib.makeLibraryPath [ mpv ]} "$out/bin/cutefish-video-player"
  '';

  meta = {
    description = "Video player for the Cutefish desktop, using libmpv";
    mainProgram = "cutefish-video-player";
  };
}
