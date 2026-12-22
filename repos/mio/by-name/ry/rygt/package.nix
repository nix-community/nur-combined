{
  lib,
  stdenv,
  callPackage,
  fetchFromGitHub,
  nix-update-script,
  cmake,
  ninja,
  pkg-config,
  git,
  python3,
  patchelf,
  qt6,
  vulkan-loader,
  alsa-lib,
  libx11,
  libxext,
  libxrandr,
}:

let
  system = stdenv.hostPlatform.system;
  isDarwin = stdenv.hostPlatform.isDarwin;
  isLinux = stdenv.hostPlatform.isLinux;
  isX86_64 = system == "x86_64-darwin" || system == "x86_64-linux";
  buildRuntimeLibs = system == "x86_64-linux";
  ffmpeg = callPackage ../../../shared/ps-ffmpeg.nix { };
  # The GT7 renderer (shadGT) as libSceVideoOut.prx, which also carries the libSceGnmDriver NIDs.
  renderer = callPackage ./renderer.nix { };
in
stdenv.mkDerivation {
  pname = "rygt";
  version = "rygt-2026-12-03-unstable-2026-12-20";

  src = fetchFromGitHub {
    name = "rygt-source";
    owner = "RyGT-Team";
    repo = "RyGT";
    rev = "3cb21477b056ea1a452a0c2d9b6038fc412394ac";
    hash = "sha256-Wyn7nJa8GBxrPvv/oDvbEj2e3hOgpAdl1zxfrMwWqOk=";
    fetchSubmodules = true;
  };

  patches = [
    ./patches/cmake-languages.patch
    ./patches/self-unwrap.patch
    ./patches/linux-placeholders.patch
    ./patches/linux-guest-self.patch
  ]
  ++ lib.optionals buildRuntimeLibs [ ./patches/gt7-posix-stub.patch ]
  ++ lib.optionals isLinux [
    ./patches/linux-dynamic-linking.patch
    ./patches/linux-gameserial.patch
    ./patches/linux-rygt-app0-env.patch
    ./patches/linux-ps4-interp.patch
    ./patches/linux-socket.patch
    ./patches/linux-runtime.patch
    ./patches/linux-videoout-mode.patch
    ./patches/linux-prx-runpath.patch
    ./patches/linux-npwebapi2.patch
  ];

  postPatch = lib.optionalString isLinux ''
    substituteInPlace core/relinker/cli/include/Cli.hpp \
      --replace-fail /lib64/ld-linux-x86-64.so.2 '${stdenv.cc.bintools.dynamicLinker}'
  '';

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    git
    python3
    qt6.wrapQtAppsHook
  ]
  ++ lib.optionals isLinux [ patchelf ];

  buildInputs = [
    qt6.qtbase
    vulkan-loader
  ]
  ++ lib.optionals isLinux [
    alsa-lib
    libx11
    libxext
    libxrandr
  ];

  cmakeFlags = [
    "-DCMAKE_BUILD_RPATH_USE_ORIGIN=ON"
    "-DRTY_BUILD_GUI=ON"
    "-DBUILD_TESTING=OFF"
    "-DRTY_ENABLE_LTO=OFF"
    "-DFFMPEG_PREBUILT_DIR=${ffmpeg}"
  ]
  # Recomp/runtime: portable x86-64-v3 (not -march=native). Renderer CMake already sets this.
  ++ lib.optionals stdenv.hostPlatform.isx86_64 [
    "-DCMAKE_C_FLAGS=-march=x86-64-v3"
    "-DCMAKE_CXX_FLAGS=-march=x86-64-v3"
  ]
  ++ lib.optionals buildRuntimeLibs [
    "-DRYGT_GT7_STUB_SOURCE_DIR=${./gt7}"
    # Keep bundled SDL2 symbols private so they cannot satisfy SDL3 imports.
    "-DCMAKE_SHARED_LINKER_FLAGS=-Wl,--exclude-libs,libSDL2.a"
  ]
  ++ lib.optionals isLinux [
    "-DSDL_ALSA_SHARED=OFF"
    "-DSDL_X11_SHARED=OFF"
  ];

  # The upstream Darwin build uses macdeployqt for the app bundle. Wrapping the
  # bundled frameworks again turns Qt dylibs into executables and breaks launch.
  dontWrapQtApps = isDarwin;

  ninjaFlags = [
    "ryty"
    "ryty-gui"
  ]
  ++ lib.optionals buildRuntimeLibs [ "libs" ];

  postBuild = lib.optionalString (isDarwin && isX86_64) ''
    $CC -dynamiclib -fPIC -o libSceTextToSpeech.prx \
      ${./gt7/gt7-stubs-posix.c} ${./gt7/gt7-stubs-posix-x86_64.S}
  '';

  postInstall = lib.optionalString buildRuntimeLibs ''
    # Replace the runtime's placeholder with the real renderer, which draws the game through
    # Vulkan and exports the GNM driver NIDs.
    install -Dm755 "${renderer}/lib/rygt/libSceVideoOut.prx" "$out/lib/rygt/libSceVideoOut.prx"
    install -Dm755 "${renderer}/lib/rygt/libSceAudio3d.prx" "$out/lib/rygt/libSceAudio3d.prx"
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 core/relinker/ryty $out/bin/ryty
    ${lib.optionalString buildRuntimeLibs ''
      install -Dm755 -t "$out/lib/rygt" core/libs/libs/*.prx
    ''}
    ${lib.optionalString (isDarwin && isX86_64) ''
      install -Dm755 -t "$out/lib/rygt" libSceTextToSpeech.prx
    ''}
    ${lib.optionalString isDarwin ''
      mkdir -p "$out/Applications" "$out/bin"
      cp -R app/gui/ryty-gui.app "$out/Applications/"
      ln -s "$out/Applications/ryty-gui.app/Contents/MacOS/ryty-gui" "$out/bin/ryty-gui"
    ''}
    ${lib.optionalString isLinux ''
      install -Dm755 app/gui/ryty-gui $out/bin/ryty-gui
    ''}
    runHook postInstall
  '';

  postFixup = lib.optionalString buildRuntimeLibs ''
    # SDL loads Vulkan by soname at runtime.
    patchelf --add-rpath "${lib.getLib vulkan-loader}/lib" "$out/lib/rygt/libSceAgcDriver.prx"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export PYTHONPATH="$PWD/../core/relinker/tests"
    python -c 'from pathlib import Path; from ElfFixture import make_elf; Path("fixture.elf").write_bytes(make_elf("test_nid"))'
    python ${./gt7/test-self-unwrap.py} fixture.elf fixture.self encrypted.self versioned.self
    ${lib.optionalString isLinux ''
      "$out/bin/ryty" --target linux --ps5 --skip-syscall-check --skip-sce-module --verify fixture.elf ported.elf
      readelf -lW ported.elf | grep -F '${stdenv.cc.bintools.dynamicLinker}'
      "$out/bin/ryty" --target linux --ps5 --skip-syscall-check --skip-sce-module --verify fixture.self ported-self.elf
      readelf -lW ported-self.elf | grep -F '${stdenv.cc.bintools.dynamicLinker}'
      python ${./test-ps4-interp.py} fixture.elf fixture-interp.elf
      "$out/bin/ryty" --target linux --ps5 --skip-syscall-check --skip-sce-module --verify fixture-interp.elf ported-interp.elf
      test "$(readelf -lW ported-interp.elf | grep -c 'Requesting program interpreter')" = 1
      readelf -lW ported-interp.elf | grep -F 'Requesting program interpreter: ${stdenv.cc.bintools.dynamicLinker}'
      if "$out/bin/ryty" --target linux --ps5 --skip-syscall-check --skip-sce-module encrypted.self encrypted.elf; then
        echo "encrypted SELF was accepted" >&2
        exit 1
      fi
      "$out/bin/ryty" --target linux --ps5 --skip-syscall-check --skip-sce-module --verify versioned.self ported-versioned.elf
      python -c 'import sys; assert b"GT7-VERSION-TAIL0123456789abcdef" in open(sys.argv[1], "rb").read()' ported-versioned.elf
    ''}
    ${lib.optionalString isDarwin ''
      "$out/bin/ryty" --target macos --ps5 --skip-syscall-check --skip-sce-module --verify fixture.elf ported
      test -e ported
      "$out/bin/ryty" --target macos --ps5 --skip-syscall-check --skip-sce-module --verify fixture.self ported-self
      test -e ported-self
      if "$out/bin/ryty" --target macos --ps5 --skip-syscall-check --skip-sce-module encrypted.self encrypted; then
        echo "encrypted SELF was accepted" >&2
        exit 1
      fi
      "$out/bin/ryty" --target macos --ps5 --skip-syscall-check --skip-sce-module --verify versioned.self ported-versioned
      python -c 'import sys; assert b"GT7-VERSION-TAIL0123456789abcdef" in open(sys.argv[1], "rb").read()' ported-versioned
    ''}
    ${lib.optionalString isX86_64 ''
      export LD_LIBRARY_PATH="$PWD''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      export DYLD_LIBRARY_PATH="$PWD''${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"
      $CC ${lib.optionalString isDarwin "-dynamiclib"} ${lib.optionalString isLinux "-shared"} -fPIC \
        -o libSceSsl.prx ${./gt7/gt7-test-forward-target.c}
      cp libSceSsl.prx libSceVideoRecordingP.prx
      python ${./gt7/test-gt7-stubs.py} "$out/lib/rygt"
    ''}
    ${lib.optionalString buildRuntimeLibs ''
      python ${./test-linux-runtime.py} "$out/lib/rygt"
      # GT7 imports these Web API 2 exports, so the loader stops without them.
      for nid in TjAutbrkr60 1OLgvahaSco KWkc6Q3tjXc; do
        nm -D "$out/lib/rygt/libSceNpWebApi2.prx" | grep -q " $nid$"
      done
    ''}
    runHook postInstallCheck
  '';

  passthru.updateScript = nix-update-script {
    attrPath = "rygt";
    extraArgs = [
      "--flake"
      "--version=branch=main"
    ];
  };

  meta = {
    description = "Native relinker and runtime libraries for PlayStation 4 and PlayStation 5 executables";
    homepage = "https://github.com/RyGT-Team/RyGT";
    license = lib.licenses.gpl2Only;
    mainProgram = "ryty-gui";
    platforms = [
      "aarch64-darwin"
      "x86_64-darwin"
      "x86_64-linux"
    ];
  };
}
