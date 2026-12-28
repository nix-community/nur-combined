{
  copyDesktopItems,
  fetchFromGitHub,
  imagemagick,
  lib,
  makeDesktopItem,
  nix-update-script,
  pandoc,
  pkg-config,
  qt6,
  stdenv,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "q5go";
  version = "2.1.3-unstable-2026-08-09";

  src = fetchFromGitHub {
    owner = "bernds";
    repo = finalAttrs.pname;
    rev = "b312a59ec849cef5906fe4e243d01ca59800d235";
    hash = "sha256-okxhEo/MhlhaD214UvK9BjyXK+qpryr28qxY9nWc9p8=";
  };

  buildInputs = builtins.attrValues {
    inherit (qt6)
      qtbase
      qtmultimedia
      qtsvg
      qt5compat
      ;
  };

  nativeBuildInputs = [
    copyDesktopItems
    imagemagick
    pandoc
    pkg-config
    qt6.qmake
    qt6.wrapQtAppsHook
  ];

  preConfigure = ''
    mkdir build && cd build
  '';

  qmakeFlags = [
    "../src/q5go.pro"
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "q5go";
      desktopName = "q5Go";
      genericName = "Go";
      exec = "q5go";
      icon = "q5go";
      mimeTypes = [
        "text/plain"
        "text/sfg"
      ];
      categories = [
        "Qt"
        "KDE"
        "Game"
        "BoardGame"
      ];
      comment = finalAttrs.meta.description;
    })
  ];

  postInstall = ''
    magick ../src/images/Bowl.ico -transparent black ../src/images/Bowl.png
    install -D ../src/images/Bowl.png $out/share/icons/hicolor/32x32/apps/q5go.png
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version=branch"
      "--version-regex"
      "(?:q5go-)?(.*)"
    ];
  };

  meta = {
    description = "A tool for Go players";
    homepage = "https://github.com/bernds/q5Go";
    mainProgram = "q5go";
    license = lib.licenses.gpl2Plus;
  };
})
