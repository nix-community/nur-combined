{
  lib,
  stdenv,
  fetchFromGitHub,
  makeWrapper,
  python3,
  nodejs_24,
  pnpm_11,
  fetchPnpmDeps,
  pnpmConfigHook,
  pnpmBuildHook,
  electron_43,
  makeDesktopItem,
  copyDesktopItems,
  maintainers,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "deemix-gui";
  version = "0.6.2";

  src = fetchFromGitHub {
    owner = "bambanah";
    repo = "deemix";
    tag = "deemix-gui@${finalAttrs.version}";
    hash = "sha256-H0LG+rJiro/Uaqu0sMUTVLNQtRkxWIPiSPJzTHW6LGo=";
  };

  __structuredAttrs = true;

  pnpmDeps = fetchPnpmDeps {
    pnpm = pnpm_11;
    inherit (finalAttrs) pname version src;
    fetcherVersion = 4;
    hash = "sha256-YuMI3uvLa8gk0rr4osQ6GvKDaEBkabRqGXUXsmUc1jM=";
  };

  nativeBuildInputs = [
    nodejs_24
    pnpm_11
    pnpmConfigHook
    pnpmBuildHook
    python3
    makeWrapper
    copyDesktopItems
  ];

  preBuild = ''
    patchShebangs node_modules packages/*/node_modules
    echo 'pmOnFail: ignore' >> pnpm-workspace.yaml
  '';

  installPhase = ''
    runHook preInstall

    # The GUI build bundles the webui server and copies its static assets into
    # packages/gui/dist/public, so this directory is self-contained.
    mkdir -p $out/share/deemix-gui
    cp -r packages/gui/dist $out/share/deemix-gui/dist
    install -Dm644 packages/gui/build/64x64.png \
      $out/share/deemix-gui/dist/build/64x64.png

    # The bundle is ESM; this package.json also gives Electron the app name
    # ("deemix") it uses for its user data directory.
    cat > $out/share/deemix-gui/package.json <<EOF
    {
      "name": "deemix",
      "version": "${finalAttrs.version}",
      "type": "module",
      "main": "dist/main.js"
    }
    EOF

    makeWrapper ${lib.getExe electron_43} $out/bin/deemix-gui \
      --add-flags $out/share/deemix-gui \
      --set NODE_ENV production \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}" \
      --inherit-argv0

    install -Dm644 packages/gui/build/icon.svg \
      $out/share/icons/hicolor/scalable/apps/deemix.svg
    install -Dm644 packages/gui/build/64x64.png \
      $out/share/icons/hicolor/64x64/apps/deemix.png

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "deemix";
      desktopName = "Deemix";
      comment = "Deezer downloader";
      icon = "deemix";
      exec = "deemix-gui";
      categories = [
        "Audio"
        "AudioVideo"
        "Player"
        "Music"
      ];
    })
  ];

  meta = with lib; {
    description = "Deezer downloader (desktop app)";
    homepage = "https://github.com/bambanah/deemix";
    changelog = "https://github.com/bambanah/deemix/releases";
    license = licenses.gpl3Only;
    sourceProvenance = with sourceTypes; [ fromSource ];
    platforms = platforms.linux;
    mainProgram = "deemix-gui";
    maintainers = with maintainers; [ greep ];
  };
})
