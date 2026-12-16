{
  fetchFromGitHub,
  fetchurl,
  lib,
  nix-update-script,
  stdenv,

  SDL2,
  alsa-lib,
  cmake,
  copyDesktopItems,
  dbus,
  fftw,
  freetype,
  glib,
  jansson,
  libGL,
  libarchive,
  liblo,
  libsamplerate,
  libx11,
  libxcursor,
  libxext,
  libxrandr,
  makeDesktopItem,
  mesa,
  pkg-config,
  python3,
  speexdsp,
}:
let
  fuzzysearchdatabase = fetchurl {
    url = "https://raw.githubusercontent.com/4ms/metamodule-rack-interface/16a6d63e4ac0bbe0a8f8d106016b630a9c3939fd/dep/include/FuzzySearchDatabase.hpp";
    hash = "sha256-bKmS2jgC7ztzkXvGG3I+B9dTwEcv6n0au4ELAkKkqvk=";
  };
in
stdenv.mkDerivation {
  pname = "cardinal";
  version = "26.02-unstable-2026-07-28";
  src = fetchFromGitHub {
    owner = "DISTRHO";
    repo = "Cardinal";
    rev = "0a530b73273afc914ec71a78e9165cd28c53b599";
    hash = "sha256-SAokO5215+5TlBbH4YM7eaDnkn/jRkHCH0nsPhsR7mA=";
    fetchSubmodules = true;
    # bitbucket seems unreachable from github's hosted runners
    preFetch = ''
      export GIT_CONFIG_COUNT=2
      export GIT_CONFIG_KEY_0=submodule.dep/fuzzysearchdatabase.active
      export GIT_CONFIG_VALUE_0=false
      export GIT_CONFIG_KEY_1=url.https://github.com/surge-synthesizer/pffft.git.insteadOf
      export GIT_CONFIG_VALUE_1=https://bitbucket.org/jpommier/pffft.git
    '';
  };

  nativeBuildInputs = [
    cmake
    copyDesktopItems
    pkg-config
    python3
  ];

  dontUseCmakeConfigure = true;

  buildInputs = [
    SDL2
    alsa-lib
    dbus
    fftw
    freetype
    glib
    jansson
    libGL
    libarchive
    liblo
    libsamplerate
    libx11
    libxcursor
    libxext
    libxrandr
    mesa
    speexdsp
  ];

  prePatch = ''
    patchShebangs ./dpf/utils/generate-ttl.sh

    mkdir -p src/Rack/dep/fuzzysearchdatabase/src
    cp ${fuzzysearchdatabase} src/Rack/dep/fuzzysearchdatabase/src/FuzzySearchDatabase.hpp
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "cardinal";
      exec = "Cardinal";
      desktopName = "Cardinal";
      categories = [
        "AudioVideo"
        "Audio"
      ];
    })
    (makeDesktopItem {
      name = "cardinal-native";
      exec = "CardinalNative";
      desktopName = "Cardinal (Native)";
      categories = [
        "AudioVideo"
        "Audio"
      ];
    })
  ];

  enableParallelBuilding = true;

  makeFlags = [
    "PREFIX=$(out)"
    "SYSDEPS=true"
  ];

  hardeningDisable = [ "format" ];

  passthru = {
    _ignoreDupe = true;
    updateScript = nix-update-script {
      extraArgs = [
        "--version"
        "branch"
      ];
    };
  };

  meta = {
    description = "Virtual modular synthesizer plugin";
    homepage = "https://github.com/DISTRHO/Cardinal";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "Cardinal";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
}
