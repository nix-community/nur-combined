{
  lib,
  llama-cpp-latest,
  mkPiExtension,
}:
let
  # package = llama-cpp-vulkan;
  package = llama-cpp-latest.override { vulkanSupport = true; };
in
mkPiExtension {
  pname = "pi-offline-provider";
  version = "0.1.0";

  # N.B.: update lockfiles with:
  # `$(nix-build -A nodejs)/bin/npm update`
  src = ./.;

  forceEmptyCache = true;
  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-57HhnO49cCMfOAgpjeEsutNJvWhFAuHgbvIlhlRPN3Q=";

  postPatch = ''
    substituteInPlace ./src/index.ts \
      --replace-fail '@llama_server@' ${lib.getExe' package "llama-server"}
  '';

  # `npmInstallHook` expects node_modules/, even though the package has no deps
  preInstall = "mkdir node_modules/";

  meta = {
    description = "Pi provider that starts a local llama.cpp server for offline LLM inference";
    maintainers = with lib.maintainers; [ colinsane ];
  };
}
