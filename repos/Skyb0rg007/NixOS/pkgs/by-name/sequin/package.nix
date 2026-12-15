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
  aws-lc,
  gtk4,
  libadwaita,
  nettle,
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
  version = "0-unstable-2026-12-13";
  __structuredAttrs = true;

  src = fetchFromGitLab {
    owner = "sequoia-pgp";
    repo = "Sequin";
    rev = "d935084829429824c7e5a02d9b87033570e9760e";
    hash = "sha256-oLGSsZV4+vuWQVwOjjHz7O2ljTM7WNl/AgytUVaavBM=";
  };

  cargoHash = "sha256-qPU+8BNBezQaQ4+T/TEoiYzQIiG7DB9cO+iVfBWwprw=";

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
    nettle
    openssl
    pcsclite
    # The camera, through the camera portal
    pipewire
    sqlite
  ];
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
