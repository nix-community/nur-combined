{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  cmake,
  clang,
  libclang,
  alsa-lib,
  chafa,
  pipewire,
  openssl,
  glib,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "cnmplayer";
  version = "1.0.2";

  src = fetchFromGitHub {
    owner = "professor-lee";
    repo = "CNMPlayer";
    tag = "v${finalAttrs.version}";
    hash = "sha256-2unmOmHkRP9vp/mQjWosQUo4IzuGL1tPHsMat8FCzCo=";
  };

  cargoHash = "sha256-AMOOpvKKV8bKK2ZL/HQ1sK3pjJJp9FkwRSFnEX+3yys=";

  nativeBuildInputs = [
    pkg-config
    cmake
    clang
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    rustPlatform.bindgenHook
  ];

  buildInputs = [
    openssl
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    alsa-lib
    chafa
    pipewire
    glib
  ];

  LIBCLANG_PATH = "${libclang.lib}/lib";

  # Timing-sensitive tests and local HTTP servers are flaky in the Nix sandbox.
  doCheck = false;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "A Rust TUI client for NetEase Cloud Music";
    homepage = "https://github.com/professor-lee/CNMPlayer";
    license = lib.licenses.agpl3Only;
    mainProgram = "cnmplayer";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    maintainers = with lib.maintainers; [ lonerOrz ];
  };
})
