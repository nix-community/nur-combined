{
  callPackage,
  cmake,
  ffmpeg,
  lib,
  ninja,
  openssl,
  pkg-config,
  qt6,
  qt6Packages,
  stdenv,
  zlib,
  zstd,
  source ? callPackage ./source.nix { },
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "cirrus-music";
  inherit (source) version src;

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    qt6.qtshadertools
    qt6.qttools
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    ffmpeg
    openssl
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtimageformats
    qt6.qtmultimedia
    qt6.qtsvg
    qt6.qtwayland
    qt6Packages.qtkeychain
    zlib
    zstd
  ];

  cmakeFlags = [
    (lib.cmakeBool "BUILD_TESTING" false)
    (lib.cmakeBool "CIRRUS_BUILD_GALLERY" false)
    (lib.cmakeFeature "CIRRUS_EXECUTABLE" "cirrus")
  ];

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    test -x $out/bin/cirrus
    test -f $out/share/applications/com.guang233.Cirrus.desktop
    test -f $out/share/icons/hicolor/scalable/apps/com.guang233.Cirrus.svg

    runHook postInstallCheck
  '';

  meta = {
    description = "Third-party NetEase Cloud Music desktop client";
    homepage = "https://github.com/Guang233/CirrusMusic";
    changelog = "https://github.com/Guang233/CirrusMusic/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "cirrus";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
