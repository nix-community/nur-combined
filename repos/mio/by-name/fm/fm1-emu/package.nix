{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  pkg-config,
  alsa-lib,
  libclang,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "fm1-emu";
  version = "0.6.1-unstable-2027-01-01";

  src = fetchFromGitHub {
    owner = "joakimeriksson";
    repo = "fm1-emu";
    rev = "c3fbb70e92f9aeb36371ba34fe8b81ad22054db0";
    hash = "sha256-lmPAkvCpMa+FeJopHLND9H3HNoEzzxOXX6cLf5PsrUY=";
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

  buildInputs =
    lib.optionals stdenv.hostPlatform.isLinux [ alsa-lib ]
    ++ lib.optionals stdenv.hostPlatform.isDarwin [ libclang ];

  env = lib.optionalAttrs stdenv.hostPlatform.isDarwin {
    LIBCLANG_PATH = "${libclang.lib}/lib";
  };

  # minifb forces -mmacosx-version-min=10.10, which makes the Metal headers'
  # availability checks hard errors in newer SDKs.
  NIX_CFLAGS_COMPILE = lib.optionalString stdenv.hostPlatform.isDarwin "-Wno-error=unguarded-availability";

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
