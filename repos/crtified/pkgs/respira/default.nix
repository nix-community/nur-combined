{ lib
, buildNpmPackage
, copyDesktopItems
, electron_43
, fetchFromGitHub
, fetchurl
, makeDesktopItem
, makeWrapper
, nodejs_22
, zip
}:

let
  electron = electron_43;

  # The Vite config normally downloads this wheel from PyPI at build
  # time, which is not possible inside the Nix build sandbox.
  pystitchWheel = fetchurl {
    url = "https://files.pythonhosted.org/packages/25/86/57f10d0e7da57dceebc7320e602084fe6112d405aadd4b524cc59c42a38b/pystitch-1.0.0-py3-none-any.whl";
    hash = "sha256-3ufLofQuij3UMOKaeIshN8FV713hIR7yjy545VHBNv0=";
  };
in
buildNpmPackage rec {
  pname = "respira";
  version = "0.12.1";

  src = fetchFromGitHub {
    owner = "jhbruhn";
    repo = "respira";
    rev = "v${version}";
    hash = "sha256-trAB2CPnqn8D75rvQoGOumVRlAdNO+mQd6vBFjLIT5s=";
  };

  npmDepsHash = "sha256-GVE/oeM+qZHMrDViskFFg05w8dOIbiUj6KbA+p2Tq3U=";

  nodejs = nodejs_22;

  nativeBuildInputs = [
    copyDesktopItems
    makeWrapper
    zip
  ];

  env = {
    ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
    CI = "1";
  };

  makeCacheWritable = true;
  npmRebuildFlags = [ "--ignore-scripts" ];

  postPatch = ''
    # The repository keeps package.json at 0.0.0; release builds inject the
    # version at build time. Put the release tag here so the app reports it.
    substituteInPlace package.json \
      --replace-fail '"version": "0.0.0"' '"version": "${version}"'

    # Use the pre-fetched pystitch wheel instead of downloading it from PyPI.
    cp ${pystitchWheel} ./pystitch-1.0.0-py3-none-any.whl
    substituteInPlace vite.config.mts \
      --replace-fail "{ package: 'pystitch', version: '1.0.0' }," "" \
      --replace-fail "throw new Error('No wheel files were downloaded')" "return;" \
      --replace-fail "viteStaticCopyPyodide()," "viteStaticCopy({ targets: [{ src: 'pystitch-1.0.0-py3-none-any.whl', dest: '.' }] }), viteStaticCopyPyodide(),"
  '';

  postConfigure = ''
    # electron-forge determines the Electron version from node_modules.
    # Make it use the pinned Electron from nixpkgs instead.
    substituteInPlace node_modules/@electron-forge/core-utils/dist/electron-version.js \
      --replace-fail "return version" "return '${electron.version}'"

    # Native modules are not required by this application, and rebuilding
    # them would need to download Electron headers.
    substituteInPlace forge.config.js \
      --replace-fail "rebuildConfig: {}," "rebuildConfig: { onlyModules: [] },"
  '';

  preBuild = ''
    # Create the Electron archive used by @electron/packager from
    # nixpkgs' Electron instead of letting it download one.
    cp -r ${electron.dist} electron-dist
    chmod -R u+w electron-dist
    pushd electron-dist
    zip -0Xqr ../electron.zip .
    popd
    rm -rf electron-dist

    substituteInPlace node_modules/@electron/packager/dist/packager.js \
      --replace-fail "await this.getElectronZipPath(downloadOpts)" "'$(pwd)/electron.zip'"
  '';

  buildPhase = ''
    runHook preBuild

    npm run electron:package

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/respira
    cp -r out/*/resources/* $out/share/respira/

    install -Dm644 public/icons/512x512.png \
      $out/share/icons/hicolor/512x512/apps/respira.png

    makeWrapper ${lib.getExe electron} $out/bin/respira \
      --add-flags "$out/share/respira/app.asar" \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}" \
      --inherit-argv0

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "respira";
      desktopName = "Respira";
      comment = "Desktop controller for the Brother PP-1 SKiTCH embroidery machine";
      exec = "respira %U";
      icon = "respira";
      categories = [
        "Utility"
        "Electronics"
      ];
      startupNotify = true;
      startupWMClass = "Respira";
    })
  ];

  meta = {
    description = "Desktop controller for the Brother PP-1 SKiTCH embroidery machine";
    homepage = "https://github.com/jhbruhn/respira";
    license = lib.licenses.asl20;
    mainProgram = "respira";
    platforms = lib.platforms.linux;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
}
