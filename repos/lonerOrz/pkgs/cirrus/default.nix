{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  qt6,
  qt6Packages,
  hicolor-icon-theme,
  ffmpeg,
  openssl,
  zlib,
  zstd,
  enableLTO ? false,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "cirrusmusic";
  version = "0.6.0";

  src = fetchFromGitHub {
    owner = "Guang233";
    repo = "CirrusMusic";
    tag = "v${finalAttrs.version}";
    hash = "sha256-VLCEadNmO+pQ93vbloilXjvLrr7dHVo6NNs8jy9rc2g=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtmultimedia
    qt6.qtwayland
    qt6.qtimageformats
    qt6.qtshadertools
    qt6Packages.qtkeychain
    hicolor-icon-theme
    ffmpeg
    openssl
    zlib
    zstd
  ];

  cmakeFlags = [
    (lib.cmakeBool "BUILD_TESTING" false)
    (lib.cmakeBool "CIRRUS_BUILD_GALLERY" false)
    (lib.cmakeFeature "CIRRUS_PACKAGE" "nix")
    (lib.cmakeFeature "CIRRUS_EXECUTABLE" "cirrus")
    (lib.cmakeBool "CMAKE_INTERPROCEDURAL_OPTIMIZATION" enableLTO)
  ];

  cmakeBuildType = "Release";

  meta = {
    description = "Third-party NetEase Cloud Music client built with C++ and Qt Quick";
    homepage = "https://github.com/Guang233/CirrusMusic";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "cirrus";
    maintainers = [ lib.maintainers.lonerOrz ];
  };
})
