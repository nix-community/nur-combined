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
in
rustPlatform.buildRustPackage {
  pname = "co2stats";
  version = "0.1.0";

  src = ./.;

  cargoLock = {
    lockFile = ./Cargo.lock;
  };

  # Cargo.toml patches gpui-pre-linux to vendor/gpui-pre-linux.
  postUnpack = ''
    mkdir -p $sourceRoot/vendor
    cp -r ${patchedGpuiPreLinux} $sourceRoot/vendor/gpui-pre-linux
    chmod -R u+w $sourceRoot/vendor/gpui-pre-linux
  '';

  nativeBuildInputs = [
    pkg-config
    copyDesktopItems
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    makeWrapper
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    desktopToDarwinBundle
  ];

  buildInputs = [
    sqlite
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux ([ systemd ] ++ linuxRuntimeLibs)
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    apple-sdk_14
    libiconv
  ];

  buildFeatures = lib.optionals stdenv.hostPlatform.isDarwin [
    "gpui-platform/runtime_shaders"
  ];

  env = lib.optionalAttrs stdenv.hostPlatform.isLinux {
    LD_LIBRARY_PATH = lib.makeLibraryPath linuxRuntimeLibs;
  };

  # The libraries above are opened at runtime, so they are not in the binary's
  # RPATH and must be added to the loader path of the wrapper.
  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    wrapProgram $out/bin/co2stats \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath linuxRuntimeLibs}
  '';

  postInstall = ''
    install -Dm644 icon.svg "$out/share/icons/hicolor/scalable/apps/co2stats.svg"
  '';

  desktopItems = [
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
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    mainProgram = "co2stats";
  };
}
