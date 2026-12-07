{
  lib,
  config,
  stdenv,
  callPackages,
  sources,
  source ? sources.crossdesk,
  cudaSupport ? config.cudaSupport,
  cudaPackages,

  xmake,
  pkg-config,
  copyDesktopItems,
  makeDesktopItem,
  addDriverRunpath,
  writableTmpDirAsHomeHook,
  writeText,

  apple-sdk_26,

  alsa-lib,
  asio_1_32_0,
  at-spi2-core,
  dav1d,
  dbus,
  freetype,
  fribidi,
  fuse3,
  glib,
  kcp,
  libayatana-appindicator,
  libdrm,
  libGL,
  libopus,
  libpulseaudio,
  libx11,
  libxcb,
  libxcursor,
  libxext,
  libxfixes,
  libxft,
  libxi,
  libxkbcommon,
  libxrandr,
  libxrender,
  libxtst,
  libyuv,
  nlohmann_json,
  openfec,
  openh264,
  openssl,
  pipewire,
  sdl3,
  slint-cpp,
  spdlog,
  systemd,
  wayland,
  zlib,
}:

assert lib.assertMsg (
  cudaSupport -> stdenv.hostPlatform.isx86_64 && stdenv.hostPlatform.isLinux
) "crossdesk: CUDA support is only available on x86_64-linux";

stdenv.mkDerivation (finalAttrs: {
  pname = "crossdesk";
  inherit (source) version src;

  patches = [
    # Use the Slint compiler and runtime from the Nix store
    ./use-system-slint.patch
    # nixpkgs no longer ships fuse2, so drop the FUSE 2 clipboard fallback
    ./disable-fuse2.patch
    # Skip building CrossDeskMicrophone.pkg, which invokes xcrun/codesign/pkgbuild and is not installed
    ./skip-macos-microphone-pkg.patch
    # desktop_common builds as C++17, where std::string_view::starts_with is unavailable
    ./fix-cpp17-starts-with.patch
  ];

  postPatch = ''
    cp ${./system-deps.lua} system-deps.lua
    sed -i '1i includes("system-deps.lua")' xmake.lua
  '';

  __structuredAttrs = true;
  strictDeps = true;

  nativeBuildInputs = [
    xmake
    pkg-config
    writableTmpDirAsHomeHook
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    addDriverRunpath
    copyDesktopItems
  ];

  buildInputs = [
    asio_1_32_0
    dav1d
    glib
    kcp
    libopus
    libyuv
    nlohmann_json
    openfec
    openh264
    openssl
    sdl3
    spdlog
    zlib
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    alsa-lib
    at-spi2-core
    dbus
    freetype
    fribidi
    fuse3
    libdrm
    libGL
    libpulseaudio
    libx11
    libxcb
    libxcursor
    libxext
    libxfixes
    libxft
    libxi
    libxkbcommon
    libxrandr
    libxrender
    libxtst
    pipewire
    systemd
    wayland
  ]
  # Upstream release builds use the macOS 26.5 SDK
  ++ lib.optionals stdenv.hostPlatform.isDarwin [ apple-sdk_26 ]
  ++ lib.optionals cudaSupport [
    cudaPackages.cuda_cudart
  ]
  ++ map (name: finalAttrs.passthru.${name}) [
    "libdatachannel'"
    "libnice'"
    "slint-cpp"
    "srtp'"
    "svt-av1'"
    "websocketpp'"
  ];

  env = {
    SLINT_COMPILER = lib.getExe' finalAttrs.passthru.slint-cpp "slint-compiler";
    CONCURRENTQUEUE_DIR = finalAttrs.passthru.concurrentqueue;
    HTTPLIB_DIR = finalAttrs.passthru.httplib;
    TINYFILEDIALOGS_DIR = finalAttrs.passthru.tinyfiledialogs;
  };

  configurePhase = ''
    runHook preConfigure

    # platform.lua only looks for these headers below /usr/include
    NIX_CFLAGS_COMPILE+=" $(pkg-config --cflags ${
      toString (
        [
          "gio-2.0"
          "nice"
          "sdl3"
          "spdlog"
        ]
        ++ lib.optionals stdenv.hostPlatform.isLinux [
          "atspi-2"
          "dbus-1"
          "freetype2"
          "libdrm"
          "libpipewire-0.3"
        ]
      )
    })"
    NIX_CFLAGS_COMPILE+=" -isystem ${finalAttrs.passthru.slint-cpp}/include/slint"
    export NIX_CFLAGS_COMPILE

    xmake global --network=private
    xmake config --yes --verbose ${
      lib.cli.toCommandLineShellGNU { explicitBool = true; } {
        mode = "release";
        CROSSDESK_VERSION = finalAttrs.version;
        USE_CUDA = cudaSupport;
        USE_DRM = stdenv.hostPlatform.isLinux;
        USE_WAYLAND = stdenv.hostPlatform.isLinux;
        CUDA_DIR = if cudaSupport then lib.getInclude cudaPackages.cuda_cudart else null;
        # xmake otherwise targets the SDK version as the minimum macOS release
        target_minver = if stdenv.hostPlatform.isDarwin then stdenv.hostPlatform.darwinMinVersion else null;
      }
    }

    runHook postConfigure
  '';

  buildPhase = ''
    runHook preBuild

    xmake build --jobs=$NIX_BUILD_CORES --verbose crossdesk

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
  ''
  + lib.optionalString stdenv.hostPlatform.isLinux ''
    install -Dm755 build/linux/*/release/crossdesk -t $out/bin
    for icon in apps/desktop/resources/linux/crossdesk_*x*.png; do
      size=''${icon##*_}
      install -Dm644 "$icon" "$out/share/icons/hicolor/''${size%.png}/apps/crossdesk.png"
    done
  ''
  + lib.optionalString stdenv.hostPlatform.isDarwin ''
    contents=$out/Applications/CrossDesk.app/Contents
    install -Dm755 build/macosx/*/release/crossdesk $contents/MacOS/CrossDesk
    install -Dm644 apps/desktop/resources/macos/crossdesk.icns -t $contents/Resources
    install -Dm644 ${finalAttrs.passthru.infoPlist} $contents/Info.plist
    mkdir -p $out/bin
    ln -s $contents/MacOS/CrossDesk $out/bin/crossdesk
  ''
  + ''
    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "crossdesk";
      desktopName = "CrossDesk";
      comment = "A simple cross-platform remote desktop client";
      exec = "crossdesk";
      icon = "crossdesk";
      startupWMClass = "crossdesk";
      categories = [ "Utility" ];
    })
    # Separate app id used by remote control windows
    (makeDesktopItem {
      name = "crossdesk-remote-control";
      desktopName = "CrossDesk Remote Control";
      comment = "Active CrossDesk remote control sessions";
      exec = "crossdesk";
      icon = "crossdesk";
      startupWMClass = "crossdesk-remote-control";
      noDisplay = true;
    })
  ];

  # Libraries loaded with dlopen at runtime
  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    patchelf $out/bin/crossdesk --add-rpath ${
      lib.makeLibraryPath [
        at-spi2-core
        (lib.getLib fuse3)
        libayatana-appindicator
        pipewire
        systemd
        wayland
      ]
    }
    addDriverRunpath $out/bin/crossdesk
  '';

  passthru = callPackages ./deps.nix { inherit finalAttrs slint-cpp; } // {
    pins = lib.importJSON source.artifacts."deps.json";
    inherit (source) slintCargoHash;
    # Mirrors apps/desktop/scripts/macos/pkg_arm64.sh
    infoPlist = writeText "Info.plist" (
      lib.generators.toPlist { escape = true; } {
        CFBundleName = "CrossDesk";
        CFBundleDisplayName = "CrossDesk";
        CFBundleIdentifier = "cn.crossdesk.app";
        CFBundleVersion = finalAttrs.version;
        CFBundleShortVersionString = finalAttrs.version;
        CFBundleExecutable = "CrossDesk";
        CFBundlePackageType = "APPL";
        CFBundleIconFile = "crossdesk.icns";
        LSMinimumSystemVersion = stdenv.hostPlatform.darwinMinVersion;
        NSHighResolutionCapable = true;
        NSAppleEventsUsageDescription = "应用需要发送 Apple 事件";
        NSScreenCaptureUsageDescription = "应用需要录屏权限以捕获屏幕内容";
      }
    );
    # fetchrix computes slintCargoHash from the pins of a new release
    fetchrix.withPins =
      { src, artifacts, ... }:
      finalAttrs.finalPackage.overrideAttrs (prevAttrs: {
        inherit src;
        passthru = prevAttrs.passthru // {
          pins = lib.importJSON artifacts."deps.json";
          slintCargoHash = lib.fakeHash;
        };
      });
  };

  meta = {
    description = "Lightweight cross-platform remote desktop software";
    homepage = "https://github.com/kunkundi/crossdesk";
    changelog = "https://github.com/kunkundi/crossdesk/commits/${finalAttrs.src.rev}";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ moraxyc ];
    mainProgram = "crossdesk";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
})
