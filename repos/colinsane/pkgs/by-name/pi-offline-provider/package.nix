{
  lib,
  llama-cpp-latest,
  mkPiExtension,
  writableTmpDirAsHomeHook,
}:
let
  # package = llama-cpp-vulkan;
  package = llama-cpp-latest.override { vulkanSupport = true; };
in
mkPiExtension {
  pname = "pi-offline-provider";
  version = "0.1.0";

  src = ./.;

  npmDeps = null;
  npmConfigHook = writableTmpDirAsHomeHook;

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
