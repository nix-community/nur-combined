{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  cmake,
  ninja,
  qt6,
  libGL,
  vulkan-loader,
  libx11,
  libxkbcommon,
  ffmpeg_8,
  libxtst,
  openh264,
  lame,
  aws-lc,
  stdenv,
  writeShellApplication,
  nix-update-script,
}:

let
  qtEnv = qt6.env "nectarlink-qt-env" (
    [
      qt6.qtbase
      qt6.qtdeclarative
      qt6.qtsvg
      qt6.qtshadertools
      qt6.qttools
    ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [ qt6.qtwayland ]
  );
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "nectarlink";
  version = "0.1.7";

  src = fetchFromGitHub {
    owner = "thtbee";
    repo = "nectarlink";
    rev = "v${finalAttrs.version}";
    hash = "sha256-BYSZc0yi/Y40btxmbasreTKGgRM6AV4aT4p0noFeyv4=";
  };

  cargoHash = "sha256-LqyHucoy3lgOoQTanr5000KuxWG0RXwZL3XSSijseoQ=";

  nativeBuildInputs = [
    pkg-config
    cmake
    ninja
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    aws-lc
    qtEnv
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtsvg
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    qt6.qtwayland
    libGL
    vulkan-loader
    libx11
    libxkbcommon
    ffmpeg_8
  ];

  dontUseCmakeConfigure = true;
  dontUseNinjaBuild = true;
  dontUseNinjaInstall = true;

  LRELEASE = "${qtEnv}/bin/lrelease";
  QT_PLUGIN_PATH = "${qtEnv}/lib/qt-6/plugins";
  QML2_IMPORT_PATH = "${qtEnv}/lib/qt-6/qml";
  NIX_CFLAGS_COMPILE = lib.optionalString stdenv.hostPlatform.isDarwin "-F${qtEnv}/lib";

  preBuild = ''
        mkdir -p "$TMPDIR/qt-wrap"
        cat > "$TMPDIR/qt-wrap/qt.conf" <<EOF_CONF
    [Paths]
    Prefix = ${qtEnv}
    Headers = include
    Libraries = lib
    Plugins = lib/qt-6/plugins
    QmlImports = lib/qt-6/qml
    EOF_CONF
        ln -s ${qtEnv}/bin/qmake "$TMPDIR/qt-wrap/qmake"
        export QMAKE="$TMPDIR/qt-wrap/qmake"
        export PATH="$TMPDIR/qt-wrap:$PATH"
  '';

  cargoBuildFlags = [
    "-p"
    "nectarlink-desktop"
    "-p"
    "nectarlink-cli"
    "-p"
    "nectarlink-mcp"
  ];

  doCheck = false;

  passthru.updateScript = writeShellApplication {
    name = "update-nectarlink";
    text = ''
      export UPDATE_NIX_ATTR_PATH="nectarlink"
      exec ${lib.escapeShellArgs (nix-update-script { })} "$@"
    '';
  };

  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    patchelf --add-rpath "${
      lib.makeLibraryPath [
        libGL
        vulkan-loader
        libx11
        libxkbcommon
        libxtst
        ffmpeg_8
        openh264
        lame
      ]
    }" "$out/bin/.nectarlink-desktop-wrapped"
  '';

  postInstall = ''
    mkdir -p "$out/share/nectarlink"
    for qm in target/*/*/nectarlink_*.qm target/*/nectarlink_*.qm; do
      if [ -f "$qm" ]; then
        cp -n "$qm" "$out/share/nectarlink/" || true
      fi
    done

    install -Dm644 desktop/packaging/linux/nectarlink.desktop "$out/share/applications/nectarlink.desktop"
    install -Dm644 desktop/packaging/linux/org.nectarlink.desktop.metainfo.xml "$out/share/metainfo/org.nectarlink.desktop.metainfo.xml"
    install -Dm644 assets/brand/icon.svg "$out/share/icons/hicolor/scalable/apps/nectarlink.svg"
    install -Dm644 assets/brand/icon-512.png "$out/share/icons/hicolor/512x512/apps/nectarlink.png"
  '';

  meta = {
    description = "Connect an Android phone with a desktop computer";
    homepage = "https://github.com/thtbee/nectarlink";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    mainProgram = "nectarlink-desktop";
  };
})
