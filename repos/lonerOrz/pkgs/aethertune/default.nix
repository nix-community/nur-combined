{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  openssl,
  pkg-config,
  mpv,
  libpulseaudio,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "aethertune";
  version = "0.12.1";

  # https://github.com/nevermore23274/AetherTune
  src = fetchFromGitHub {
    owner = "nevermore23274";
    repo = "AetherTune";
    tag = "v${finalAttrs.version}";
    hash = "sha256-OD0M8lL2n4Adh0a/MseDJRpVy7RGkdGACjZGqKNaO0o=";
  };

  cargoHash = "sha256-FjCgI2GYlfw5soJA3ndyUZQswp3h+Q3/sfFONKihQf8=";

  # Skip tests on Darwin: reqwest's system-configuration feature panics in the sandbox, though they pass on Linux.
  doCheck = !stdenv.hostPlatform.isDarwin;

  buildInputs = [ openssl ];
  nativeBuildInputs = [ pkg-config ];
  propagatedBuildInputs = [
    mpv
    libpulseaudio
  ];

  meta = {
    description = "terminal-based internet radio player with real-time audio visualization, built in Rust";
    homepage = "https://github.com/nevermore23274/AetherTune";
    license = lib.licenses.mit;
    mainProgram = "AetherTune";
    maintainers = with lib.maintainers; [ lonerOrz ];
  };
})
