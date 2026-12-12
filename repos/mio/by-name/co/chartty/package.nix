{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
  python3,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  desktopToDarwinBundle,
}:

let
  python = python3.withPackages (ps: [
    ps.pyserial
    ps.tkinter
  ]);
in
stdenvNoCC.mkDerivation {
  pname = "chartty";
  version = "1.0.0-unstable-2026-11-03";

  patches = [ ./serial-close-race.patch ];

  src = fetchurl {
    url = "https://pcdoodle.com/co2.zip";
    curlOpts = "-A 'Mozilla/5.0' -e 'https://pcdoodle.com/co2'";
    hash = "sha256-9yeQHbYRyR0kevWNHP/PNLrHpUAsecrTle3+kpJpyBQ=";
  };

  nativeBuildInputs = [
    makeWrapper
    unzip
    copyDesktopItems
  ]
  ++ lib.optionals stdenvNoCC.hostPlatform.isDarwin [ desktopToDarwinBundle ];

  unpackPhase = ''
    runHook preUnpack
    mkdir source
    cd source
    unzip "$src" 'co2/CharTTY Source/*'
    runHook postUnpack
  '';

  doCheck = true;

  checkPhase = ''
    runHook preCheck
    ${python}/bin/python ${./serial-close-race-test.py} "co2/CharTTY Source/chartty.py"
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 "co2/CharTTY Source/chartty.py" "$out/share/chartty/chartty.py"
    install -Dm644 "co2/CharTTY Source/appicon.png" "$out/share/chartty/appicon.png"
    install -Dm644 "co2/CharTTY Source/README.md" "$out/share/doc/chartty/README.md"

    substituteInPlace "$out/share/chartty/chartty.py" \
      --replace-fail 'APP_DIR = Path(__file__).resolve().parent' \
        'APP_DIR = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share")) / "chartty"' \
      --replace-fail 'APP_ICON_PATH = APP_DIR / "appicon.png"' \
        'APP_ICON_PATH = Path(__file__).resolve().parent / "appicon.png"'
    sed -i '/^APP_DIR = /a APP_DIR.mkdir(parents=True, exist_ok=True)' \
      "$out/share/chartty/chartty.py"

    makeWrapper ${python}/bin/python "$out/bin/chartty" \
      --add-flags "$out/share/chartty/chartty.py"
    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "chartty";
      exec = "chartty";
      comment = "Desktop serial and keyboard reader for the CO2Card prototype";
      desktopName = "CharTTY";
      genericName = "Serial terminal";
      icon = "chartty";
      categories = [ "Utility" ];
    })
  ];

  postInstall = ''
    install -Dm644 "$out/share/chartty/appicon.png" "$out/share/icons/hicolor/512x512/apps/chartty.png"
  '';

  meta = {
    description = "Desktop serial and keyboard reader for the CO2Card prototype";
    homepage = "https://pcdoodle.com/co2";
    license = lib.licenses.unfree;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    mainProgram = "chartty";
  };
}
