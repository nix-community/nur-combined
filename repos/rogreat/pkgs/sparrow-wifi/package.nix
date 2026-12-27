{
  lib,
  fetchFromGitHub,
  copyDesktopItems,
  imagemagick,
  iw,
  makeDesktopItem,
  python3Packages,
  qt5,
  usbutils,
}:

python3Packages.buildPythonApplication (finalAttrs: {
  pname = "sparrow-wifi";
  version = "2.0";

  src = fetchFromGitHub {
    owner = "ghostop14";
    repo = "sparrow-wifi";
    tag = "v${finalAttrs.version}";
    hash = "sha256-rmN7hGnt+zDAsRdJXC2KmJrhgmjxCPZgjpRlQ/HbPZA=";
  };

  nativeBuildInputs = [
    copyDesktopItems
    imagemagick
    qt5.wrapQtAppsHook
  ];

  nativeCheckInputs = [ python3Packages.pytestCheckHook ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/${python3Packages.python.sitePackages}
    cp *.py $out/${python3Packages.python.sitePackages}

    mkdir -p $out/share/icons/hicolor/64x64/apps
    magick wifi_icon.png -resize 64x64 -gravity center -extent 64x64 \
        $out/share/icons/hicolor/64x64/apps/sparrow_wifi.png

    runHook postInstall
  '';

  preFixup = ''
    makeWrapper ${python3Packages.python.interpreter} $out/bin/sparrow-wifi \
        --add-flags "-m sparrow-wifi" \
        ''${qtWrapperArgs[@]} \
        --set PYTHONPATH $out/${python3Packages.python.sitePackages}:$PYTHONPATH \
        --set PATH ${
          lib.makeBinPath [
            iw
            usbutils
          ]
        }
  '';

  # https://github.com/ghostop14/sparrow-wifi/blob/master/requirements.txt
  dependencies = with python3Packages; [
    # qscintilla
    pyqtchart
    gps3
    # dronekit
    # manuf
    python-dateutil
    numpy
    matplotlib
    requests
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "sparrow-wifi";
      categories = [
        "Network"
        "Utility"
      ];
      comment = "WiFi and Bluetooth Analyzer";
      desktopName = "Sparrow WiFi";
      exec = "sparrow-wifi";
      icon = "sparrow_wifi";
    })
  ];

  dontWrapQtApps = true;

  enabledTestPaths = [ "tests/" ];

  pyproject = false;

  meta = {
    description = "Next-Gen GUI-based WiFi and Bluetooth Analyzer for Linux";
    homepage = "https://github.com/ghostop14/sparrow-wifi";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ RoGreat ];
    platforms = lib.platforms.linux;
    mainProgram = "sparrow-wifi";
  };
})
