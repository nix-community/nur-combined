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
  version = "0.1.0-beta.1-unstable-2026-12-11";

  src = fetchFromGitHub {
    owner = "flectar";
    repo = "mail";
    rev = "7b33216ae606b998abac8f10bf7c75149776b4a3";
    hash = "sha256-VlrgoeBXx4oPkrpQCsLFa05F496Kr6+qkPvjgTfY+TI=";
  };

  cargoHash = "sha256-eO5gQ/GzW2e2usiQEQ7q5C37h6VrZq+8IIJFXL7wEQ4=";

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
