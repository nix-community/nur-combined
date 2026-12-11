{
  lib,
  stdenv,
  bun,
  electron_43,
  magnitude,
  makeWrapper,
  libarchive,
  makeDesktopItem,
  copyDesktopItems,
  nodejs,
  ripgrep,
}:

let
  inherit (magnitude) version src upstreamVersion;
  inherit (magnitude) deps;

in
stdenv.mkDerivation {
  pname = "magnitude-desktop";
  inherit version src;
  nativeBuildInputs = [
    bun
    makeWrapper
    libarchive
    copyDesktopItems
    nodejs
  ];
  dontConfigure = true;
  dontFixup = true;
  buildPhase = ''
    runHook preBuild
    cp -a ${deps} node_modules
    chmod -R u+w node_modules
    export MAGNITUDE_NODE_HEADERS="$PWD/node_modules/node-api-headers/include"
    bun run packages/version/scripts/generate-version.ts
    bun run packages/daemon-management/scripts/build-native.ts
    bun run desktop/scripts/build-native.ts
    # electron-vite explicitly rejects Bun at runtime; its upstream build script
    # delegates directly to this same CLI after the two Bun native-build steps.
    (cd desktop && node ../node_modules/electron-vite/bin/electron-vite.js build)
    runHook postBuild
  '';
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share/magnitude" "$out/bin" "$out/share/icons/hicolor/256x256/apps"
    cat > "$out/bin/magnitude-service-runner" <<'EOF'
    #!/bin/sh
    # The source-tree desktop bootstrap sets a development installation path.
    # Let the release-versioned ACN resolve its matching published inference runtime.
    unset MAGNITUDE_ICN_PATH
    export MAGNITUDE_ACN_VERSION="${upstreamVersion}"
    exec ${bun}/bin/bun "$@"
    EOF
    chmod +x "$out/bin/magnitude-service-runner"
    cp -a . "$out/share/magnitude/"
    install -Dm644 assets/brand/application-icon.png "$out/share/icons/hicolor/256x256/apps/magnitude.png"
    makeWrapper ${lib.getExe electron_43} "$out/bin/magnitude-desktop" \
      --add-flags "$out/share/magnitude/desktop/out/main/main.js" \
      --set MAGNITUDE_ACN_VERSION "${upstreamVersion}" \
      --set MAGNITUDE_BUN_PATH "$out/bin/magnitude-service-runner" \
      --prefix PATH : ${
        lib.makeBinPath [
          bun
          ripgrep
        ]
      }
    runHook postInstall
  '';
  desktopItems = [
    (makeDesktopItem {
      name = "magnitude-desktop";
      desktopName = "Magnitude";
      comment = "Local AI coding agent";
      exec = "magnitude-desktop";
      icon = "magnitude";
      categories = [ "Development" ];
    })
  ];
  passthru = { inherit deps; };
  meta = {
    description = "Magnitude desktop coding agent (source build)";
    homepage = "https://github.com/magnitudedev/magnitude";
    license = lib.licenses.asl20;
    mainProgram = "magnitude-desktop";
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
  };
}
