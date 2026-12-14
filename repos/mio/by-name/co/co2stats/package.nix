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

let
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

  nativeBuildInputs = [
    pkg-config
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    copyDesktopItems
    makeWrapper
  ];

  buildInputs = [
    sqlite
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux ([ systemd ] ++ linuxRuntimeLibs);

  env = lib.optionalAttrs stdenv.hostPlatform.isLinux {
    LD_LIBRARY_PATH = lib.makeLibraryPath linuxRuntimeLibs;
  };

  # The libraries above are opened at runtime, so they are not in the binary's
  # RPATH and must be added to the loader path of the wrapper.
  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    wrapProgram $out/bin/co2stats \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath linuxRuntimeLibs}
  '';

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
