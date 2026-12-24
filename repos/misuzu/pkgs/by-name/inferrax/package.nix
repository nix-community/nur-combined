{
  lib,
  fetchFromGitHub,
  rustPlatform,
  apple-sdk_27,
  darwinMinVersionHook,
  nix-update-script,
}:

rustPlatform.buildRustPackage {
  pname = "inferrax";
  version = "0.1.0-unstable-2026-12-23";

  src = fetchFromGitHub {
    owner = "erfanzar";
    repo = "inferrax";
    rev = "73e865941808c9824c820388ad6aa9ae50ac0fb4";
    hash = "sha256-1YWja0poouwkLRQiHXRfmH4/cJFQkgFVmdqAQqrPVJc=";
  };

  cargoHash = "sha256-rwOHyZglXbKU28+rdDp20G7eyYEu2p6WC6R8R/09raY=";

  # Metal 4.1 code paths are only compiled in with the macOS 27 SDK
  buildInputs = [
    apple-sdk_27
    # Metal 4 classes are used without availability guards
    (darwinMinVersionHook "26.0")
  ];

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "Inference-only LLM engine and OpenAI/Anthropic compatible server for Apple Silicon";
    homepage = "https://github.com/erfanzar/inferrax";
    license = lib.licenses.mit;
    mainProgram = "inferrax";
    maintainers = with lib.maintainers; [ misuzu ];
    platforms = [ "aarch64-darwin" ];
  };
}
