{
  lib,
  fetchFromGitLab,
  rustPlatform,
  autoPatchelfHook,
  capnproto,
  desktop-file-utils,
  mold,
  pkg-config,
  wrapGAppsHook4,
  writableTmpDirAsHomeHook,
  aws-lc,
  gtk4,
  libadwaita,
  nettle_3,
  openssl,
  pcsclite,
  pipewire,
  sqlite,
  wayland,
  libxkbcommon,
  libglvnd,
  vulkan-loader,
  rust-skia,
  nix-update-script,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "sequin";
  version = "0-unstable-2026-12-20";
  __structuredAttrs = true;

  src = fetchFromGitLab {
    owner = "sequoia-pgp";
    repo = "Sequin";
    rev = "e234fb2f197aeda9670120b3a73b324de95f47b0";
    hash = "sha256-w08iS7+u5Wxp5k4Fs5gKpl4Y3eiRi6it2ntXO8jZc3o=";
  };

  cargoHash = "sha256-x0UR2G2CuSeGC80DqCvgv8sGKzUyJLHjW39jCjCsMCA=";

  nativeBuildInputs = [
    autoPatchelfHook
    rustPlatform.bindgenHook
    wrapGAppsHook4
    capnproto
    desktop-file-utils
    mold
    pkg-config
  ];
  buildInputs = [
    aws-lc
    gtk4
    libadwaita
    nettle_3 # nettle-sys does not support nettle 4
    openssl
    pcsclite
    # The camera, through the camera portal
    pipewire
    sqlite
  ];
  # index::test_index creates its database under $HOME
  nativeCheckInputs = [ writableTmpDirAsHomeHook ];

  # dlopen()ed: Slint's Skia renderer tries a wgpu (Vulkan) surface first.
  runtimeDependencies = [
    libxkbcommon
    libglvnd
    vulkan-loader
    wayland
  ];

  env.SKIA_BINARIES_URL = "file://${rust-skia}/skia-binaries.tar.gz";

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "Contact-centric PGP certificate manager built on Sequoia";
    homepage = "https://gitlab.com/sequoia-pgp/sequin";
    # sequin sources are LGPL-2.0-or-later, but uses Slint which requires GPL-3.0-only
    license = lib.licenses.gpl3Only;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "sequin";
    maintainers = [ lib.maintainers.skyesoss ];
  };
})
