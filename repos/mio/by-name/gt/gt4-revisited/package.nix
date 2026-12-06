{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  sdl3,
  zlib,
  cacert,
  git,
  nix,
  nix-prefetch-git,
  nixfmt,
  python3,
  writeShellApplication,
  makeWrapper,
  desktopToDarwinBundle,
  gt4,
  pname ? "gt4-revisited",
  # The disc image opened by default when the package embeds a game at build
  # time. gt4-revisited-launcher calls this expression with withGame = false,
  # where the disc is instead chosen at run time.
  game ? gt4,
  withGame ? true,
}:

let
  version = "0.1.5";

  # cmake/Dependencies.cmake fetches libchdr at configure time; the sandbox has
  # no network, so it gets the same pinned source tree GT3 Revisited's package
  # hands it.
  libchdr = fetchFromGitHub {
    owner = "rtissera";
    repo = "libchdr";
    tag = "v0.3.0";
    hash = "sha256-jBk3Kd4q3HO3i2SxS0mBpQ80Vfm8vj1PQMXouK6Y/+k=";
  };
in
stdenv.mkDerivation {
  inherit pname;
  inherit version;

  src = fetchFromGitHub {
    owner = "matt-pulsipher";
    repo = "GT4-revisited";
    tag = "v${version}";
    hash = "sha256-J84FHk+/5/A/Lf8vUZdKsloUqxVf1w83WLNlRfX6KDk=";
    fetchSubmodules = true;
  };

  # gt4r_diff passes fixed-text messages to a printf wrapper with no
  # arguments; Nix's format hardening makes that an error.
  patches = [
    ./0001-print-fixed-text-with-fputs.patch
    # Nix owns package updates; the app must not offer the upstream download.
    ./0002-disable-update-download.patch
    # Install the desktop payload and let desktopToDarwinBundle make the .app.
    ./0003-use-desktop-to-darwin-bundle.patch
  ];

  nativeBuildInputs = [
    cmake
    ninja
  ]
  ++ lib.optional withGame makeWrapper
  ++ lib.optional stdenv.hostPlatform.isDarwin desktopToDarwinBundle;

  buildInputs = [
    sdl3
    zlib
  ];

  cmakeFlags = [
    "-DFETCHCONTENT_SOURCE_DIR_LIBCHDR=${libchdr}"
    # desktopToDarwinBundle creates the .app from the installed desktop entry
    # and icon, avoiding upstream's sips/iconutil/codesign bundle phase.
    "-DGT4R_MAC_BUNDLE=OFF"
  ];

  # The suite runs without a disc image; the disc tests skip. Keep SDL off the
  # host's display and audio and give the app a scratch data folder.
  doCheck = true;
  checkPhase = ''
    runHook preCheck
    export SDL_VIDEODRIVER=dummy
    export SDL_AUDIODRIVER=dummy
    export GT4R_DATA_DIR="$TMPDIR/gt4r-data"
    ./gt4r_tests
    runHook postCheck
  '';

  # Upstream's Unix desktop payload: gt4r, gt4tool, the desktop entry, the
  # icon, the docs and the font licenses. On macOS desktopToDarwinBundle turns
  # this into the .app. No game data.
  installPhase = ''
    runHook preInstall
    cmake --install . --prefix $out
    runHook postInstall
  '';

  # gt4-revisited wraps gt4r with the disc from the game argument: it is
  # passed first, and gt4r keeps the last positional disc, so an image named
  # on the command line still overrides it. gt4-revisited-launcher does not
  # embed a disc; it is an alias for gt4r, which reads the disc named at run
  # time.
  postFixup =
    lib.optionalString withGame ''
      wrapProgram $out/bin/gt4r --add-flags ${lib.escapeShellArg (toString game)}
    ''
    + lib.optionalString (!withGame) ''
      ln -s gt4r $out/bin/gt4-revisited-launcher
    ''
    + lib.optionalString stdenv.hostPlatform.isDarwin ''
      plist="$out/Applications/GT4 Revisited.app/Contents/Info.plist"
      cat > "$plist" <<EOF
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0">
      <dict>
        <key>CFBundleDevelopmentRegion</key>
        <string>en</string>
        <key>CFBundleExecutable</key>
        <string>GT4 Revisited</string>
        <key>CFBundleIconFile</key>
        <string>gt4r.icns</string>
        <key>CFBundleIdentifier</key>
        <string>org.gt4revisited.gt4r</string>
        <key>CFBundleInfoDictionaryVersion</key>
        <string>6.0</string>
        <key>CFBundleName</key>
        <string>GT4 Revisited</string>
        <key>CFBundleDisplayName</key>
        <string>GT4 Revisited</string>
        <key>CFBundlePackageType</key>
        <string>APPL</string>
        <key>CFBundleShortVersionString</key>
        <string>${version}</string>
        <key>CFBundleVersion</key>
        <string>${version}</string>
        <key>LSApplicationCategoryType</key>
        <string>public.app-category.racing-games</string>
        <key>LSMinimumSystemVersion</key>
        <string>12.0</string>
        <key>NSHighResolutionCapable</key>
        <true/>
        <key>GCSupportsControllerUserInteraction</key>
        <true/>
        <key>NSLocalNetworkUsageDescription</key>
        <string>GT4 Revisited finds and joins Multi-LAN Races on your local network.</string>
        <key>CFBundleDocumentTypes</key>
        <array>
          <dict>
            <key>CFBundleTypeName</key>
            <string>PS2 disc image</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>CFBundleTypeExtensions</key>
            <array>
              <string>iso</string>
              <string>chd</string>
            </array>
          </dict>
        </array>
      </dict>
      </plist>
      EOF
    '';

  passthru = {
    updateScript = writeShellApplication {
      name = "update-gt4-revisited";
      runtimeInputs = [
        cacert
        git
        nix
        nix-prefetch-git
        nixfmt
        python3
      ];
      text = ''
        export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
        export UPDATE_NIX_ATTR_PATH="gt4-revisited"
        exec ${python3}/bin/python3 ${./update.py} "$@"
      '';
    };
  };

  meta = {
    description =
      if withGame then
        "Gran Turismo 4 engine reimplementation on GT3 Revisited's engine (embeds a disc image)"
      else
        "Launcher for GT4 Revisited with the disc image chosen at run time";
    longDescription =
      if withGame then
        ''
          GT4 Revisited reimplements Gran Turismo 4 for modern platforms on GT3
          Revisited's shared engine. It contains no game code, data or assets:
          everything is read at run time from a disc image made from your own
          copy. This package embeds the image given by the `game` argument
          (the `gt4` ISO by default) as `gt4r`'s default disc; another image
          named on the command line overrides it. The release also ships
          `gt4tool`, a command-line tool for inspecting the disc's files.
        ''
      else
        ''
          GT4 Revisited reimplements Gran Turismo 4 for modern platforms on GT3
          Revisited's shared engine. It contains no game code, data or assets:
          everything is read at run time from a disc image made from your own
          copy. This package embeds no disc: name yours when you run it
          (`gt4-revisited-launcher /path/to/Gran-Turismo-4.iso`). The release
          also ships `gt4tool`, a command-line tool for inspecting the disc's
          files.
        '';
    homepage = "https://github.com/matt-pulsipher/GT4-revisited";
    changelog = "https://github.com/matt-pulsipher/GT4-revisited/releases/tag/v${version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    mainProgram = if withGame then "gt4r" else "gt4-revisited-launcher";
    # Upstream's macOS release is Apple silicon. desktopToDarwinBundle builds
    # the .app from the installed desktop entry and icon, instead of upstream's
    # sips/iconutil/codesign bundle phase, which cannot run in the Nix sandbox.
    platforms = [
      "aarch64-darwin"
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
