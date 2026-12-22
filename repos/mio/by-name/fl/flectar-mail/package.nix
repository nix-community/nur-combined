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
  version = "0.1.0-beta.1-unstable-2026-12-21";

  src = fetchFromGitHub {
    owner = "flectar";
    repo = "mail";
    rev = "0dd0e4be2afd010b105881960a7a77102b813025";
    hash = "sha256-YyHoiOoYMqElDKvFVIeTHzDDUdoWqPgAsbeLRp+us7Q=";
  };

  cargoHash = "sha256-liCUJbWp+TOdSUMJLLmAIPX7II/EkH1bXHjiujP21Uk=";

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
