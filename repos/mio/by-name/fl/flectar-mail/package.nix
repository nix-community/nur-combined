{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  nix-update,
  python3,
  writeShellApplication,
  openssl,
  sqlite,
  dbus,
  fontconfig,
  freetype,
  libxkbcommon,
  wayland,
  libGL,
  vulkan-loader,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "flectar-mail";
  version = "0.1.0-beta.1-unstable-2026-12-18";

  src = fetchFromGitHub {
    owner = "flectar";
    repo = "mail";
    rev = "318e5461b249f9a25326749e8f8af28e03a82c52";
    hash = "sha256-yPXJNk7ozOM+IA16xhQX3/WXeoCZBv/qE1eLpRU94IM=";
  };

  cargoHash = "sha256-eWI1xiDPUbpKwXSMgTAZ79jLlmU26Tdc5MvI+lzvmwU=";

  nativeBuildInputs = [
    pkg-config
    python3
  ];

  buildInputs = [
    openssl
    sqlite
    dbus
    fontconfig
    freetype
    libxkbcommon
    wayland
    libGL
    vulkan-loader
  ];

  # The upstream lib tests reference DevelopmentFileCredentialStore behind
  # debug_assertions, but Nixpkgs runs Cargo's check phase with release flags.
  # This currently makes the test target fail to compile.
  doCheck = false;

  cargoBuildFlags = [
    "--bin"
    "flectar-mail"
  ];
  passthru.updateScript = writeShellApplication {
    name = "update-flectar-mail";
    runtimeInputs = [
      nix-update
      python3
    ];
    text = ''
      exec python3 ${./update.py} "$@"
    '';
  };

  meta = {
    description = "Native email client built with Rust, Slint, and Blitz";
    homepage = "https://github.com/flectar/mail";
    license = lib.licenses.agpl3Only;
    mainProgram = "flectar-mail";
    platforms = lib.platforms.linux;
  };
})
