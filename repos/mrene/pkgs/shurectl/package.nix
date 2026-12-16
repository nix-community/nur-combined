{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  alsa-lib,
  udev,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "shurectl";
  version = "2.21.2";

  src = fetchFromGitHub {
    owner = "Humblemonk";
    repo = "shurectl";
    tag = "v${finalAttrs.version}";
    hash = "sha256-KxVPK5ffjRCk2S1f0TIgCluNbBIXGlwc4Jcn/HwKOrY=";
  };

  cargoHash = "sha256-jnosZEMHUl+YqWQCc1wJVUXmxpqWKvG4dtrkvkkSqT4=";

  # This test adds the wall-clock time of two 60 ms fake writes to its fake
  # clock and expects the next poll within 300 ms, so it fails on loaded builders.
  checkFlags = [ "--skip=tests::a_write_pushes_the_next_live_poll_back" ];

  nativeBuildInputs = [ pkg-config ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    alsa-lib
    udev
  ];

  postInstall = lib.optionalString stdenv.hostPlatform.isLinux ''
    install -Dm644 62-shure.rules -t $out/lib/udev/rules.d
  '';

  meta = {
    description = "Terminal UI configurator for Shure USB microphones and audio interfaces";
    homepage = "https://github.com/Humblemonk/shurectl";
    changelog = "https://github.com/Humblemonk/shurectl/blob/v${finalAttrs.version}/doc/CHANGELOG.md";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ mrene ];
    mainProgram = "shurectl";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
})
