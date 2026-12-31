{
  lib,
  stdenv,
  fetchFromGitHub,
  pkg-config,
  libogg,
  libtheora,
  libvorbis,
}:

stdenv.mkDerivation {
  pname = "theoraplay";
  version = "0-unstable-2026-04-28";

  src = fetchFromGitHub {
    owner = "icculus";
    repo = "theoraplay";
    rev = "ec1aad1ee43592f216946cdc03b1ee4c4e1e2e59";
    hash = "sha256-jEPzvfncFAZSsnryesUbWKshLqb3FmOFMSBouFVNEfM=";
  };

  nativeBuildInputs = [ pkg-config ];

  propagatedBuildInputs = [
    libogg
    libtheora
    libvorbis
  ];

  # upstream has no build system: build a shared library with threading
  # enabled, plus a pkg-config file
  buildPhase = ''
    runHook preBuild
    $CC $CFLAGS -O2 -fPIC -shared -DTHEORAPLAY_ONLY_SINGLE_THREADED=0 \
      -Wl,-soname,libtheoraplay.so.0 \
      -o libtheoraplay.so.0 theoraplay.c \
      $(pkg-config --cflags --libs theoradec vorbis ogg) -lpthread
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 libtheoraplay.so.0 $out/lib/libtheoraplay.so.0
    ln -s libtheoraplay.so.0 $out/lib/libtheoraplay.so
    install -Dm644 theoraplay.h $out/include/theoraplay.h
    install -Dm644 LICENSE.txt $out/share/doc/theoraplay/LICENSE.txt

    mkdir -p $out/lib/pkgconfig
    cat > $out/lib/pkgconfig/theoraplay.pc <<PC
    prefix=$out
    libdir=\''${prefix}/lib
    includedir=\''${prefix}/include

    Name: theoraplay
    Description: Library to make decoding of Ogg Theora videos easier
    Version: 0
    Requires.private: theoradec vorbis ogg
    Libs: -L\''${libdir} -ltheoraplay
    Cflags: -I\''${includedir}
    PC
    runHook postInstall
  '';

  meta = {
    description = "Library to make decoding of Ogg Theora videos easier";
    homepage = "https://github.com/icculus/theoraplay";
    license = lib.licenses.zlib;
    maintainers =
      let
        m = lib.maintainers or { };
      in
      lib.optionals (m ? szanko) [ m.szanko ];
    platforms = lib.platforms.unix;
  };
}
