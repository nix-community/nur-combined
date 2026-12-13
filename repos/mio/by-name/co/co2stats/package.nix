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
}:

rustPlatform.buildRustPackage {
  pname = "co2stats";
  version = "0.1.0";

  src = ./.;

  cargoLock = {
    lockFile = ./Cargo.lock;
  };

  nativeBuildInputs = [
    pkg-config
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    copyDesktopItems
  ];

  buildInputs = [
    sqlite
    systemd
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    libxcb
    libxkbcommon
    wayland
    vulkan-loader
    libGL
    fontconfig
    freetype
  ];

  env = lib.optionalAttrs stdenv.hostPlatform.isLinux {
    LD_LIBRARY_PATH = lib.makeLibraryPath [
      wayland
      vulkan-loader
      libGL
      libxkbcommon
      fontconfig
      freetype
    ];
  };

  desktopItems = lib.optionals stdenv.hostPlatform.isLinux [
    (makeDesktopItem {
      name = "co2stats";
      exec = "co2stats";
      desktopName = "CO2Stats";
      genericName = "Serial terminal";
      comment = "Desktop serial and keyboard reader for the CO2Card prototype (gpui/Rust)";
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
