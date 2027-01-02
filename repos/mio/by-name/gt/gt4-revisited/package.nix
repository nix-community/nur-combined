{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchzip,
  cmake,
  ninja,
  sdl3,
  zlib,
  curl,
  cacert,
  git,
  nix,
  nix-prefetch-git,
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
  version = "0.5.1";

  # cmake/Dependencies.cmake fetches Lua from lua.org at configure time; the
  # sandbox has no network, so it gets this pinned source tree instead.
  luaSrc = fetchzip {
    url = "https://www.lua.org/ftp/lua-5.5.1.tar.gz";
    hash = "sha256-vb3Nt5dMPL/G6L1MmJPGQnQT3F8p6iK6Gu2F/cG00ho=";
  };

  # engine/gt3r/cmake/RetroAchievements.cmake fetches rcheevos from GitHub; apply
  # its follow-up patch here because FetchContent_SOURCE_DIR skips PATCH_COMMAND.
  rcheevosSrc = stdenv.mkDerivation {
    pname = "rcheevos-source";
    version = "12.5.0";
    src = fetchFromGitHub {
      owner = "RetroAchievements";
      repo = "rcheevos";
      rev = "1433173220a7eaede6a9ed7a18e94117be1821e0";
      hash = "sha256-bZVhIZXi98X/uF2306OvVnlvl1wcacKc8DPRmFR19KQ=";
    };
    dontBuild = true;
    installPhase = ''
            mkdir -p "$out"
            cp -r . "$out/"
            substituteInPlace "$out/src/rcheevos/rc_internal.h" \
              --replace-fail 'RC_OFFSETOF((*(container_type*)NULL),trailing_field)' 'offsetof(container_type, trailing_field)' \
              --replace-fail '#include "rc_util.h"' "#include \"rc_util.h\"
      #include <stddef.h>"
    '';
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

  # cmake/Speex.cmake fetches Speex's decoder sources the same way; the tag is
  # upstream's pin in that file.
  speex = fetchFromGitHub {
    owner = "xiph";
    repo = "speex";
    tag = "Speex-1.2.1";
    hash = "sha256-DOGUcvkvYCJ5OqNrMEncVpJf+tgf8CfNuZfb7dzoDzs=";
  };

  # zstd fetched through FetchContent since this revision.
  zstdSrc = fetchFromGitHub {
    owner = "facebook";
    repo = "zstd";
    tag = "v1.5.7";
    hash = "sha256-tNFWIT9ydfozB8dWcmTMuZLCQmQudTFJIkSr0aG7S44=";
  };

  # Dependencies.cmake fetches zlib's source for the course-data deflater even
  # when a system zlib is found. Hand it the pinned source tree.
  zlibSrc = fetchFromGitHub {
    owner = "madler";
    repo = "zlib";
    tag = "v1.3.1";
    hash = "sha256-TkPLWSN5QcPlL9D0kc/yhH0/puE9bFND24aj5NVDKYs=";
  };

  # And the shader-mod compilers.
  glslangSrc = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "glslang";
    tag = "16.6.0";
    hash = "sha256-Dg51nelPWj19Ug1Eo2NFerDoSxEB0mo8VWsRWkNgcn8=";
  };
  spirvCrossSrc = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "SPIRV-Cross";
    tag = "vulkan-sdk-1.4.363.0";
    hash = "sha256-9ET3qtdCeCUC069lAtEhDCUi85qedllOncwn7Hx6zJk=";
  };
in
stdenv.mkDerivation {
  inherit pname;
  inherit version;

  src = fetchFromGitHub {
    owner = "matt-pulsipher";
    repo = "GT4-revisited";
    tag = "v${version}";
    hash = "sha256-JmEhC2Qv+yOAmMcXeg7oPvRafYCsOn37k5XCf0AR36A=";
    fetchSubmodules = true;
  };

  # gt4r_diff passes fixed-text messages to a printf wrapper with no
  # arguments; Nix's format hardening makes that an error.
  patches = [
    # Nix owns package updates; the app must not offer the upstream download.
    ./0002-disable-update-download.patch
    # Camera look also on I / J / K / L, as Project Dodo has it.
    ./0003-keyboard-camera-ijkl.patch
    # Backspace works like Minus, as in Project Dodo.
    ./0004-backspace-minus.patch
  ];

  nativeBuildInputs = [
    cmake
    ninja
  ]
  ++ lib.optional withGame makeWrapper;

  buildInputs = [
    sdl3
    zlib
    curl
  ];

  cmakeFlags = [
    "-DFETCHCONTENT_SOURCE_DIR_LUA=${luaSrc}"
    "-DFETCHCONTENT_SOURCE_DIR_RCHEEVOS=${rcheevosSrc}"
    "-DFETCHCONTENT_SOURCE_DIR_LIBCHDR=${libchdr}"
    "-DFETCHCONTENT_SOURCE_DIR_SPEEX=${speex}"
    "-DFETCHCONTENT_SOURCE_DIR_ZSTD_UPSTREAM=${zstdSrc}"
    "-DFETCHCONTENT_SOURCE_DIR_ZLIB=${zlibSrc}"
    "-DFETCHCONTENT_SOURCE_DIR_GLSLANG=${glslangSrc}"
    "-DFETCHCONTENT_SOURCE_DIR_SPIRV_CROSS=${spirvCrossSrc}"
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    "-DGT4R_MAC_BUNDLE=ON"
    "-DCMAKE_OSX_DEPLOYMENT_TARGET=12.0"
  ];

  # Upstream's bundle phase uses the host's sips, iconutil and codesign, which
  # the Darwin sandbox and Nix PATH do not expose.
  __noChroot = stdenv.hostPlatform.isDarwin;

  preConfigure = lib.optionalString stdenv.hostPlatform.isDarwin ''
    hostTools="$TMPDIR/gt4r-host-tools"
    mkdir -p "$hostTools"
    for tool in sips iconutil codesign; do
      if [ ! -x "/usr/bin/$tool" ]; then
        echo "gt4-revisited: /usr/bin/$tool is required for GT4R_MAC_BUNDLE=ON" >&2
        exit 1
      fi
      ln -s "/usr/bin/$tool" "$hostTools/$tool"
    done
    export PATH="$hostTools:$PATH"
  '';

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

  # Upstream's install rules: the Unix desktop payload on Linux, or gt4r.app on
  # macOS, plus gt4tool, the docs and the font licenses. No game data.
  installPhase = ''
    runHook preInstall
    cmake --install . --prefix $out
    runHook postInstall
  '';

  # gt4-revisited wraps gt4r with the disc from the game argument: it is passed
  # first, and gt4r keeps the last positional disc, so an image named on the
  # command line still overrides it. gt4-revisited-launcher does not embed a
  # disc; it is an alias for gt4r, which reads the disc named at run time.
  postFixup =
    lib.optionalString withGame (
      if stdenv.hostPlatform.isDarwin then
        ''
          app="$out/gt4r.app"
          exe="$app/Contents/MacOS/gt4r"
          wrapProgram "$exe" --add-flags ${lib.escapeShellArg (toString game)}
          /usr/bin/codesign --force --deep --sign - "$app"
          mkdir -p "$out/bin"
          ln -s ../gt4r.app/Contents/MacOS/gt4r "$out/bin/gt4r"
        ''
      else
        ''
          wrapProgram $out/bin/gt4r --add-flags ${lib.escapeShellArg (toString game)}
        ''
    )
    + lib.optionalString (!withGame) (
      if stdenv.hostPlatform.isDarwin then
        ''
          mkdir -p "$out/bin"
          ln -s ../gt4r.app/Contents/MacOS/gt4r "$out/bin/gt4-revisited-launcher"
        ''
      else
        ''
          ln -s gt4r $out/bin/gt4-revisited-launcher
        ''
    );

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
    # Upstream's macOS release is Apple silicon and uses its own .app bundle
    # packaging step.
    platforms = [
      "aarch64-darwin"
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
