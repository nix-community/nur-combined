{
  lib,
  stdenv,
  asar,
  buildNpmPackage,
  copyDesktopItems,
  electron_44,
  fetchFromGitHub,
  makeDesktopItem,
  makeWrapper,
  nodejs_24,
  perl,
  zip,
}:

buildNpmPackage (finalAttrs: {
  pname = "balena-etcher";
  version = "2.1.12";

  src = fetchFromGitHub {
    owner = "balena-io";
    repo = "etcher";
    tag = "v${finalAttrs.version}";
    hash = "sha256-86s+kmlshUWxtA78OrEX2PosECWMFPxcap84FUyrLas=";
  };

  nodejs = nodejs_24;
  npmDepsHash = "sha256-yTwXWZxmZ0r5KnHoon59p4ckkNxoFVe9xd+P3yQapGs=";
  makeCacheWritable = true;
  npmInstallFlags = [ "--ignore-scripts" ];
  npmRebuildFlags = [ "--ignore-scripts" ];

  nativeBuildInputs = [
    asar
    copyDesktopItems
    makeWrapper
    nodejs_24
    perl
    zip
  ];

  env = {
    ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
    ELECTRON_SKIP_NOTARIZATION = "1";
    ETCHER_NODE_PATH = "${nodejs_24}/bin/node";
    ETCHER_NODEDIR = "${nodejs_24}";
    npm_config_build_from_source = "true";
  };

  patches = [ ./sidecar-wrapper.patch ];

  dontNpmBuild = true;

  buildPhase = ''
    runHook preBuild

    # electron-forge expects the Electron package to contain its runtime,
    # while Nix provides that runtime separately.
    cp -R ${electron_44.dist} node_modules/electron/dist
    chmod -R u+w node_modules/electron/dist

    # npm install runs with --ignore-scripts, and the sidecar runs on plain Node
    # rather than on the app's Electron, so its native addons are built here.
    # lzma-native is left alone: it ships a prebuilt N-API binary.
    for addon in \
      @ronomon/direct-io \
      bufferutil \
      drivelist \
      fs-xattr \
      macos-alias \
      mountutils \
      usb \
      utf-8-validate \
      xxhash-addon; do
      echo "building $addon"
      (
        cd "node_modules/$addon"
        ${nodejs_24}/bin/node ${nodejs_24}/lib/node_modules/npm/node_modules/node-gyp/bin/node-gyp.js \
          rebuild --nodedir=${nodejs_24}
      )
    done

    export npm_config_nodedir=${electron_44.headers}
    substituteInPlace node_modules/@electron-forge/core-utils/dist/electron-version.js \
      --replace-fail "return version" "return '${electron_44.version}'"

    mkdir -p .electron-packager/electron-zips
    electronPlatform=${stdenv.hostPlatform.node.platform}
    electronArch=${stdenv.hostPlatform.node.arch}
    electronZip="$(pwd)/.electron-packager/electron-zips/electron-v${electron_44.version}-$electronPlatform-$electronArch.zip"
    pushd node_modules/electron/dist
    zip -0Xqr "$electronZip" .
    popd
    substituteInPlace node_modules/@electron/packager/dist/packager.js \
      --replace-fail "await this.getElectronZipPath(downloadOpts)" \
        "'$electronZip'"

    npm exec -- electron-forge package \
      --platform="$electronPlatform" \
      --arch="$electronArch"

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    # Upstream names the packaged app after package.json, which is "Etcher".
    appDir=$(find out -mindepth 1 -maxdepth 1 -type d -name 'Etcher-*' | head -1)
    test -n "$appDir"

    mkdir -p $out/bin
    if [[ "${lib.boolToString stdenv.hostPlatform.isDarwin}" == true ]]; then
      app=$(find "$appDir" -mindepth 1 -maxdepth 1 -type d -name '*.app' | head -1)
      appName=$(basename "$app" .app)
      mkdir -p $out/Applications
      cp -R "$app" $out/Applications/
      resourcesDir=$out/Applications/$appName.app/Contents/Resources
      makeWrapper $out/Applications/$appName.app/Contents/MacOS/$appName \
        $out/bin/balena-etcher
    else
      mkdir -p $out/lib/balena-etcher
      cp -R "$appDir"/. $out/lib/balena-etcher/
      resourcesDir=$out/lib/balena-etcher/resources
      executable=$(find $out/lib/balena-etcher -mindepth 1 -maxdepth 1 -type f -name 'etcher*' | head -1)
      test -n "$executable"
      makeWrapper "$executable" $out/bin/balena-etcher
    fi

    # The sidecar runs under plain Node, which cannot resolve modules from an
    # Electron asar archive as a normal filesystem tree. The webpack plugin also
    # leaves node_modules out of the app, so it gets the runtime deps here.
    asar extract "$resourcesDir/app.asar" "$resourcesDir/sidecar-app"
        npm ls --omit=dev --parseable --all 2>/dev/null |
      tail -n +2 |
      grep -E "^$PWD/node_modules/(@[^/]+/)?[^/]+$" |
      grep -vx "$PWD/node_modules/electron" |
      while read -r dep; do
        rel="''${dep#$PWD/}"
        mkdir -p "$resourcesDir/sidecar-app/$(dirname "$rel")"
        cp -R "$dep" "$resourcesDir/sidecar-app/$rel"
      done

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "balena-etcher";
      exec = "balena-etcher %U";
      icon = "balena-etcher";
      desktopName = "balenaEtcher";
      comment = finalAttrs.meta.description;
      categories = [ "Utility" ];
    })
  ];

  postInstall = ''
    install -Dm644 assets/icon.png $out/share/icons/hicolor/512x512/apps/balena-etcher.png
  '';

  meta = {
    description = "Flash OS images to SD cards and USB drives";
    homepage = "https://github.com/balena-io/etcher";
    license = lib.licenses.asl20;
    mainProgram = "balena-etcher";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
})
