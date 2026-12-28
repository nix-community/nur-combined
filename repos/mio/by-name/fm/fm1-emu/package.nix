{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  alsa-lib,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "fm1-emu";
  version = "0.6.1-unstable-2026-12-23";

  src = fetchFromGitHub {
    owner = "joakimeriksson";
    repo = "fm1-emu";
    rev = "80943d68cb508865701e057a755be468e51d8837";
    hash = "sha256-EN9oqoqUOp5Hq4Tuh2RyID8qdlM1Dkl7cvnn/xXcLL4=";
  };

  cargoHash = "sha256-W79L/ZZY/iL89iJypscXw0OVKpAxIIfCj80N1eVKXlg=";

  # Only the two native binaries; fm1-web is the wasm build and fm1-plugin has
  # its own workspace for the DAW plugin.
  cargoBuildFlags = [
    "-p"
    "fm1-live"
    "-p"
    "fm1-emu"
  ];

  nativeBuildInputs = [ pkg-config ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [ alsa-lib ];

  # fm1-live's remote_e2e test skips itself without reference/firmwares, and
  # the build script falls back to "unknown" when git/.git is absent.
  doCheck = true;

  passthru.updateScript = nix-update-script {
    attrPath = "fm1-emu";
    extraArgs = [ "--version=branch=master" ];
  };

  meta = {
    description = "Emulator for the M-VAVE FM-1 pocket synth";
    homepage = "https://github.com/joakimeriksson/fm1-emu";
    license = lib.licenses.mit;
    mainProgram = "fm1-live";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
})
