{
  lib,
  stdenv,
  callPackage,
  fetchFromGitHub,
  cmake,
  ninja,
  clang,
  pkg-config,
  runCommand,
  writeShellScriptBin,
  meson,
  llvm,
  llvmPackages,
  apple-sdk_26,
  spirv-tools,
  spirv-llvm-translator,
  qt6,
  python3,
  makeDesktopItem,
  copyDesktopItems,
  libx11,
  libxext,
  libxcursor,
  libxi,
  libxrandr,
  libxfixes,
  libxscrnsaver,
  libxtst,
  wayland,
  libdecor,
  libxkbcommon,
  alsa-lib,
  libpulseaudio,
  openal,
  udev,
  util-linux,
  libGL,
  vulkan-headers,
  vulkan-loader,
  writeShellApplication,
  git,
  nix,
  nix-prefetch-git,
  patch,
  cacert,
}:

let
  version = "1.21";
  isDarwin = stdenv.hostPlatform.isDarwin;
  src = fetchFromGitHub {
    owner = "junminlee2004";
    repo = "GR2port";
    tag = "v${version}";
    fetchSubmodules = true;
    hash = "sha256-HlPAlm1pvUoE9RtvOxzqATB3FjR/0uHU0E7pfq6HLUw=";
  };
  ffmpeg = callPackage ../../../shared/ps-ffmpeg.nix { withWebM = false; };
  llvmClangLibs = runCommand "gr2port-llvm-clang-libs" { } ''
    mkdir -p "$out/lib"
    for file in ${llvm.lib}/lib/*; do
      ln -s "$file" "$out/lib/$(basename "$file")"
    done
    for file in ${llvmPackages.clang-unwrapped.lib}/lib/libclang*; do
      ln -sf "$file" "$out/lib/$(basename "$file")"
    done
  '';
  llvmConfig = writeShellScriptBin "llvm-config" ''
    if [ "$#" -eq 1 ] && [ "$1" = --libdir ]; then
      echo "${llvmClangLibs}/lib"
    else
      exec ${llvm.dev}/bin/llvm-config "$@"
    fi
  '';
  darwinPython = python3.withPackages (ps: [
    ps.mako
    ps.packaging
    ps.pyyaml
  ]);
in
stdenv.mkDerivation {
  pname = "gr2port";
  inherit version;

  inherit src;

  patches = [
    ./ffmpeg-local.patch
    ./kosmickrisp-llvm-config.patch
    ./kosmickrisp-llvm-config-path.patch
    ./macos-icon-sips.patch
  ];

  nativeBuildInputs = [
    cmake
    ninja
    clang
    pkg-config
  ]
  ++ lib.optionals isDarwin [
    meson
    llvmConfig
    llvm
    spirv-tools
    spirv-llvm-translator
    qt6.qttools
    darwinPython
  ]
  ++ lib.optionals (!isDarwin) [
    copyDesktopItems
    qt6.wrapQtAppsHook
    python3
  ];

  buildInputs =
    lib.optionals isDarwin [
      apple-sdk_26
      qt6.qtbase
      llvmPackages.clang-unwrapped.dev
      llvmPackages.clang-unwrapped.lib
    ]
    ++ lib.optionals (!isDarwin) [
      # Upstream's Linux CI dependency list; SDL3 and the Qt launcher need these.
      libx11
      libxext
      libxcursor
      libxi
      libxrandr
      libxfixes
      libxscrnsaver
      libxtst
      wayland
      libdecor
      libxkbcommon
      alsa-lib
      libpulseaudio
      openal
      udev
      util-linux
      libGL
      vulkan-headers
      vulkan-loader
      qt6.qtbase
      qt6.qtwayland
    ];
  dontWrapQtApps = isDarwin;
  dontStrip = isDarwin;

  cmakeFlags = [
    "-DCMAKE_C_COMPILER=clang"
    "-DCMAKE_CXX_COMPILER=clang++"
    "-DENABLE_UPDATER=OFF"
    "-DCMAKE_INSTALL_PREFIX=${placeholder "out"}"
    "-DFETCHCONTENT_SOURCE_DIR_FMT=${src}/externals/fmt"
    "-DFFMPEG_ROOT=${ffmpeg}"
    "-DCMAKE_CXX_SCAN_FOR_MODULES=OFF"
  ]
  ++ lib.optionals isDarwin [
    "-DKK_LLVM_CONFIG=${llvmConfig}/bin/llvm-config"
  ]
  ++ lib.optionals isDarwin [
    "-DENABLE_RECOMPILED_MODE=ON"
    "-DCMAKE_PREFIX_PATH=${qt6.qtbase}"
    "-DCMAKE_CXX_SCAN_FOR_MODULES=OFF"
  ];

  postBuild = lib.optionalString isDarwin ''
    export GITHUB_WORKSPACE="$(dirname "$PWD")"
    PATH="/usr/bin:/bin:/usr/sbin:/sbin:$PATH" \
      "$GITHUB_WORKSPACE/.github/workflows/scripts/macos-app-sdl.sh" "$PWD"
  '';

  desktopItems = lib.optionals (!isDarwin) [
    (makeDesktopItem {
      name = "gr2port";
      desktopName = "GR2port";
      genericName = "Gravity Rush 2 native port";
      comment = "Native PC port of Gravity Rush 2";
      exec = "gr2port";
      icon = "gr2port";
      categories = [ "Game" ];
    })
  ];

  postInstall = ''
    ${lib.optionalString isDarwin ''
      mkdir -p "$out/Applications" "$out/bin"
      cp -R "Gravity Rush 2™.app" "$out/Applications/"
      rm -f "$out/bin/gr2port"
      ln -s "$out/Applications/Gravity Rush 2™.app/Contents/MacOS/gr2port" "$out/bin/gr2port"
    ''}
    ${lib.optionalString (!isDarwin) ''
      install -Dm644 ${src}/src/resources/gr2port.png \
        "$out/share/icons/hicolor/256x256/apps/gr2port.png"
    ''}
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/gr2port" --help > gr2port-help.txt
    grep -F -- '--game' gr2port-help.txt
    runHook postInstallCheck
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-gr2port";
    runtimeInputs = [
      git
      nix
      nix-prefetch-git
      patch
      python3
    ];
    text = ''
      export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
      exec python3 ${./update.py}
    '';
  };

  meta = {
    description = "Native PC port of Gravity Rush 2";
    homepage = "https://github.com/junminlee2004/GR2port";
    license = lib.licenses.gpl2Plus;
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
    mainProgram = "gr2port";
  };
}
// lib.optionalAttrs isDarwin {
  __noChroot = true;
}
