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
  nixfmt,
  python3,
  writeShellApplication,
  makeWrapper,
  gt4,
  pname ? "gt4-revisited",
  # The disc image opened by default when the package embeds a game at build
  # time. gt4-revisited-launcher calls this expression with withGame = false,
  # where the disc is instead chosen at run time.
  game ? gt4,
  withGame ? true,
}:

let
  version = "0.1.4";

  # The shared engine is the GT3-revisited submodule pinned by this release.
  # It is fetched on its own so the pin is visible here and update.py moves it
  # together with the game's source.
  engineRev = "fb905fcc88fa0a174dff1a2201b74a4e58a8c2cd";
  engineHash = "sha256-0WiUjia7z2yE5DoVl/nLM7tHlsTvRG8Ll9e91eab3l8=";

  gt3r = fetchFromGitHub {
    owner = "matt-pulsipher";
    repo = "GT3-revisited";
    rev = engineRev;
    hash = engineHash;
  };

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
    hash = "sha256-MlTkZy9jaVFHraBQ9TJNwc/WyNaeHpmX/yZ46mwjg+g=";
  };

  # gt4r_diff passes fixed-text messages to a printf wrapper with no
  # arguments; Nix's format hardening makes that an error.
  patches = [ ./0001-print-fixed-text-with-fputs.patch ];

  # The release's submodule is not part of the source archive. Put the pinned
  # engine where the top-level CMakeLists.txt looks for it.
  postPatch = ''
    rm -rf engine/gt3r
    cp -r ${gt3r} engine/gt3r
  '';

  nativeBuildInputs = [
    cmake
    ninja
  ]
  ++ lib.optional withGame makeWrapper;

  buildInputs = [
    sdl3
    zlib
  ];

  cmakeFlags = [ "-DFETCHCONTENT_SOURCE_DIR_LIBCHDR=${libchdr}" ];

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

  # Upstream's install rules for Linux: gt4r, gt4tool, the desktop entry, the
  # icon, the docs and the font licenses. No game data.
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
    '';

  passthru = {
    updateScript = writeShellApplication {
      name = "update-gt4-revisited";
      runtimeInputs = [
        cacert
        git
        nix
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
    # Upstream's desktop package is the macOS app bundle and its Linux package
    # is x86_64; macOS needs its bundle step (sips, iconutil, codesign) and is
    # not enabled here.
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
