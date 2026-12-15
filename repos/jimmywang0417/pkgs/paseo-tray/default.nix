{
  lib,
  stdenv,
  rustPlatform,
  rustc,
  rustPackages_1_98 ? null,
  fetchFromGitHub,
  autoPatchelfHook,
  makeWrapper,
  pkg-config,
  desktop-file-utils,
  fontconfig,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  libxrandr,
  wayland,
  xdg-utils,
  paseo ? null,
}:
let
  # The locked parlance crate needs Rust 1.96. NixOS 26.05 defaults to 1.95.
  platform = if lib.versionOlder rustc.version "1.96" then rustPackages_1_98.rustPlatform else rustPlatform;
in
platform.buildRustPackage {
  pname = "paseo-tray";
  version = "0-unstable-2026-12-07";

  src = fetchFromGitHub {
    owner = "ArcticLampyrid";
    repo = "paseo-tray";
    rev = "82e75453cfc5ee5e901e02f9f1628ee5b4ed8305";
    hash = "sha256-CEm2inKQhTwELHrLO/7ik1uncxY/M94wvUdL/TgpiSc=";
  };
  cargoLock.lockFile = ./Cargo.lock;

  # Leave existing daemons alone on both startup and exit, unless configured.
  patches = [ ./manual-daemon.patch ];
  env.CARGO_PROFILE_RELEASE_LTO = "false";

  nativeBuildInputs = [
    autoPatchelfHook
    desktop-file-utils
    makeWrapper
    pkg-config
  ];
  buildInputs = [
    fontconfig
    libxkbcommon
    stdenv.cc.cc.lib
  ];

  # Slint's winit backend loads these on demand on X11 and Wayland.
  runtimeDependencies = [
    libx11
    libxcb
    libxcursor
    libxi
    libxkbcommon
    libxrandr
    wayland
  ];

  postInstall = ''
    install -Dm644 packaging/paseo-tray.desktop "$out/share/applications/paseo-tray.desktop"
    desktop-file-validate "$out/share/applications/paseo-tray.desktop"
    install -Dm644 assets/paseo-logo.svg "$out/share/icons/hicolor/scalable/apps/paseo-tray.svg"
    install -Dm644 assets/NOTICE "$out/share/licenses/paseo-tray/NOTICE"
    # Older Nixpkgs releases lack paseo. Users can also select a CLI in Tray settings.
    wrapProgram "$out/bin/paseo-tray" \
      --suffix PATH : "${lib.makeBinPath ([ xdg-utils ] ++ lib.optional (paseo != null) paseo)}"
  '';

  meta = {
    description = "StatusNotifierItem tray controller for the Paseo daemon";
    homepage = "https://github.com/ArcticLampyrid/paseo-tray";
    license = with lib.licenses; [
      gpl3Only
      asl20 # Paseo logo
    ];
    mainProgram = "paseo-tray";
    platforms = [ "x86_64-linux" ];
  };
}
