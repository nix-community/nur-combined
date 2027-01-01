{
  lib,
  stdenv,
  rustPlatform,
  pkg-config,
  sqlite,
  systemd,
  libxcb,
  libxkbcommon,
  wayland,
  vulkan-loader,
  libGL,
  fontconfig,
  freetype,
  makeWrapper,
  copyDesktopItems,
  makeDesktopItem,
  desktopToDarwinBundle,
  apple-sdk_14,
  libiconv,
  fetchzip,
  applyPatches,
  vkd3d,
}:

let
  # Upstream gpui-pre 0.3.14 ignores touchscreen input on Wayland. Our patch
  # (same touch hunks as omnimux) turns wl_touch into mouse and scroll events.
  patchedGpuiPreLinux = applyPatches {
    name = "gpui-pre-linux-0.3.14-patched";
    src = fetchzip {
      url = "https://static.crates.io/crates/gpui-pre-linux/gpui-pre-linux-0.3.14.crate";
      hash = "sha256-O2MZWsvkGtey5VUZGJFSWWHaeyGFVfUePiNJcHPIJYU=";
      extension = "tar.gz";
    };
    patches = [ ./patches/gpui-pre-linux-touch.patch ];
  };
  # GPUI's release build embeds Direct3D shaders. Use the build host's
  # vkd3d-compiler to produce DXBC when targeting Windows from another OS.
  patchedGpuiPreWindows = applyPatches {
    name = "gpui-pre-windows-0.3.14-patched";
    src = fetchzip {
      url = "https://static.crates.io/crates/gpui-pre-windows/gpui-pre-windows-0.3.14.crate";
      hash = "sha256-DNg1FaQFHYwjSJzhtiAlqOqjo5J3CA98f2fVcd3nOvE=";
      extension = "tar.gz";
    };
    patches = [ ./patches/gpui-pre-windows-cross-shaders.patch ];
  };
  # Window system and GPU libraries that gpui loads with dlopen at runtime.
  linuxRuntimeLibs = [
    libxcb
    libxkbcommon
    wayland
    vulkan-loader
    libGL
    fontconfig
    freetype
  ];
  inherit (stdenv) buildPlatform hostPlatform;
in
rustPlatform.buildRustPackage {
  pname = "co2stats";
  version = "0.1.0";

  src = ./.;

  cargoLock = {
    lockFile = ./Cargo.lock;
  };

  # Cargo resolves both patched crates even when it only builds one of them.
  postUnpack = ''
    mkdir -p $sourceRoot/vendor
    cp -r ${patchedGpuiPreLinux} $sourceRoot/vendor/gpui-pre-linux
    cp -r ${patchedGpuiPreWindows} $sourceRoot/vendor/gpui-pre-windows
    chmod -R u+w $sourceRoot/vendor
  '';

  nativeBuildInputs = [
    pkg-config
  ]
  ++ lib.optionals (!hostPlatform.isWindows) [
    copyDesktopItems
  ]
  ++ lib.optionals (hostPlatform.isWindows && !buildPlatform.isWindows) [
    vkd3d
  ]
  ++ lib.optionals hostPlatform.isLinux [
    makeWrapper
  ]
  ++ lib.optionals hostPlatform.isDarwin [
    desktopToDarwinBundle
  ];

  buildInputs =
    lib.optionals (!hostPlatform.isWindows) [
      sqlite
    ]
    ++ lib.optionals hostPlatform.isLinux ([ systemd ] ++ linuxRuntimeLibs)
    ++ lib.optionals hostPlatform.isDarwin [
      apple-sdk_14
      libiconv
    ];

  buildFeatures = lib.optionals hostPlatform.isDarwin [
    "gpui-platform/runtime_shaders"
  ];

  doCheck = buildPlatform.canExecute hostPlatform;

  env = lib.optionalAttrs hostPlatform.isLinux {
    LD_LIBRARY_PATH = lib.makeLibraryPath linuxRuntimeLibs;
  };

  # The libraries above are opened at runtime, so they are not in the binary's
  # RPATH and must be added to the loader path of the wrapper.
  postFixup = lib.optionalString hostPlatform.isLinux ''
    wrapProgram $out/bin/co2stats \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath linuxRuntimeLibs}
  '';

  postInstall = lib.optionalString (!hostPlatform.isWindows) ''
    install -Dm644 icon.svg "$out/share/icons/hicolor/scalable/apps/co2stats.svg"
  '';

  desktopItems = lib.optionals (!hostPlatform.isWindows) [
    (makeDesktopItem {
      name = "co2stats";
      exec = "co2stats";
      desktopName = "CO2Stats";
      genericName = "Serial terminal";
      comment = "Desktop serial and keyboard reader for the CO2Card prototype (gpui/Rust)";
      icon = "co2stats";
      categories = [ "Utility" ];
    })
  ];

  meta = {
    description = "Desktop serial and keyboard reader for the CO2Card prototype (gpui/Rust)";
    homepage = "https://pcdoodle.com/co2";
    license = lib.licenses.unfree;
    platforms = lib.platforms.linux ++ lib.platforms.darwin ++ [ "x86_64-windows" ];
    mainProgram = "co2stats${hostPlatform.extensions.executable}";
  };
}
