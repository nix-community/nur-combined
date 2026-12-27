{
  lib,
  stdenv,
  fetchFromGitHub,
  pkg-config,
  qt6,
  nix-update-script,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "zoyi-gui";
  version = "0.1.32";

  src = fetchFromGitHub {
    owner = "fletto2";
    repo = "zoyi_gui";
    tag = "v${finalAttrs.version}";
    hash = "sha256-LZkv5aiiicYRmKRPlNXCqSzqJGQvNIyHve3w21k78ug=";
  };

  nativeBuildInputs = [
    pkg-config
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtserialport
    qt6.qtconnectivity
  ];

  buildPhase = ''
    runHook preBuild
    make -f Makefile.linux BUILD=build/linux -j"$NIX_BUILD_CORES"
    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    make -f Makefile.linux BUILD=build/linux -j"$NIX_BUILD_CORES" test
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 build/linux/zoyi_gui "$out/bin/zoyi_gui"
    install -Dm644 packaging/zoyi_gui.desktop "$out/share/applications/zoyi_gui.desktop"
    install -Dm644 packaging/zoyi_gui.png "$out/share/icons/hicolor/256x256/apps/zoyi_gui.png"
    install -Dm644 packaging/zoyi_gui.svg "$out/share/icons/hicolor/scalable/apps/zoyi_gui.svg"
    install -Dm644 LICENSE "$out/share/licenses/zoyi-gui/LICENSE"
    install -Dm644 fonts/IBM-Plex-OFL.txt "$out/share/licenses/zoyi-gui/IBM-Plex-OFL.txt"
    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { attrPath = "zoyi-gui"; };

  meta = {
    description = "Desktop app for ZOYI ZT703S/ZT706S scopemeters running OpenOSC firmware";
    homepage = "https://github.com/fletto2/zoyi_gui";
    license = lib.licenses.mit;
    mainProgram = "zoyi_gui";
    platforms = lib.platforms.linux;
  };
})
