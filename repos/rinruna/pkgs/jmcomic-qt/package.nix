# Built from source with the nixpkgs PySide6 stack.
{
  lib,
  stdenv,
  src,
  version,
  python3,
  qt6,
  fetchPypi,
  makeWrapper,
  copyDesktopItems,
  makeDesktopItem,
  writeShellScriptBin,
}:

let
  inherit (python3.pkgs) buildPythonPackage;

  # jmcomic and commonx are not packaged in nixpkgs.
  commonx = buildPythonPackage rec {
    pname = "commonx";
    version = "0.6.41";
    format = "setuptools";

    src = fetchPypi {
      pname = "commonx";
      inherit version;
      hash = "sha256-jZS1dLNRVZCMfDDRD7h4zaQKqAt9980AcRy7jPbxVmo=";
    };

    doCheck = false;

    meta = {
      description = "Python common toolkit used by jmcomic";
      homepage = "https://github.com/hect0x7/common";
      license = lib.licenses.mit;
    };
  };

  jmcomic = buildPythonPackage rec {
    pname = "jmcomic";
    version = "2.6.20";
    format = "setuptools";

    src = fetchPypi {
      pname = "jmcomic";
      inherit version;
      hash = "sha256-22k0GktBFGqOul0fwDOKS+k1i/hiKjqjyhvUil3IufY=";
    };

    propagatedBuildInputs = with python3.pkgs; [
      commonx
      curl-cffi
      pillow
      pycryptodome
      pyyaml
    ];

    doCheck = false;

    meta = {
      description = "Python API for JMComic";
      homepage = "https://github.com/hect0x7/JMComic-Crawler-Python";
      license = lib.licenses.mit;
    };
  };

  pythonEnv = python3.withPackages (
    ps: with ps; [
      pyside6
      pillow
      pillow-jxl-plugin
      beautifulsoup4
      lxml
      pycryptodomex
      pycryptodome
      pysocks
      natsort
      curl-cffi
      webdavclient3
      tqdm
      pysmb
      smbprotocol
      cachetools
      requests
      pyyaml
      commonx
      jmcomic
    ]
  );

  # nixpkgs ships no PySide6 CLI tools; the Qt tools can emit Python code.
  pyside-tools-rcc = writeShellScriptBin "pyside6-rcc" ''
    exec ${qt6.qtbase}/libexec/rcc -g python "$@"
  '';
in

stdenv.mkDerivation (finalAttrs: {
  pname = "jmcomic-qt";
  inherit version src;

  nativeBuildInputs = [
    pyside-tools-rcc
    makeWrapper
    copyDesktopItems
    qt6.wrapQtAppsHook
  ];

  buildInputs = [ qt6.qtwayland ];

  postPatch = ''
    # The import is unused and distutils is gone since Python 3.12.
    substituteInPlace src/view/download/download_format_widget.py \
      --replace-fail 'from distutils.dir_util import create_tree' ""
  '';

  buildPhase = ''
    runHook preBuild

    # UI modules are committed upstream; only the compiled Qt resource is generated.
    pyside6-rcc -o src/images_rc.py res/images.qrc

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/jmcomic-qt
    cp -r src res $out/share/jmcomic-qt/

    makeWrapper ${pythonEnv}/bin/python3 $out/bin/jmcomic-qt \
      --add-flags "$out/share/jmcomic-qt/src/start.py" \
      --set QT_IMAGEIO_MAXALLOC 10000000000000000000000000000000000000000000000000000000000000000

    install -Dm644 res/icon/logo_round.png \
      $out/share/icons/hicolor/512x512/apps/jmcomic-qt.png

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "jmcomic-qt";
      desktopName = "JMComic";
      comment = "Desktop client for JMComic";
      exec = "jmcomic-qt %U";
      icon = "jmcomic-qt";
      categories = [
        "Network"
        "Graphics"
      ];
      startupWMClass = "JMComic";
    })
  ];

  meta = {
    description = "Desktop client for JMComic";
    homepage = "https://github.com/tonquer/JMComic-qt";
    changelog = "https://github.com/tonquer/JMComic-qt/releases";
    license = lib.licenses.lgpl3Plus;
    mainProgram = "jmcomic-qt";
    platforms = [ "x86_64-linux" ];
  };
})
