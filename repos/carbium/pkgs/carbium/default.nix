{
  lib,
  stdenvNoCC,
  importNpmLock,
  makeBinaryWrapper,
  nodejs,
  versionCheckHook,
}:

let
  # carbium from npm and the packages it needs, each fetched by the hash in package-lock.json (scripts/bump.sh writes it)
  nodeModules = importNpmLock.buildNodeModules {
    npmRoot = ./.;
    inherit nodejs;
  };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "carbium";
  inherit ((lib.importJSON ./package-lock.json).packages."node_modules/carbium") version;

  dontUnpack = true;

  nativeBuildInputs = [ makeBinaryWrapper ];

  installPhase = ''
    runHook preInstall
    makeWrapper ${lib.getExe nodejs} $out/bin/carbium \
      --add-flags ${nodeModules}/node_modules/carbium/dist/bin.mjs \
      --set-default CARBIUM_NO_UPDATE_NOTIFIER 1
    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  meta = {
    description = "Command line for Carbium's Solana RPC, DAS, WebSocket, quote and webhook services";
    homepage = "https://carbium.sh/sdk/cli";
    downloadPage = "https://www.npmjs.com/package/carbium";
    changelog = "https://github.com/carbium-sh/carbium-js/releases/tag/cli-v${finalAttrs.version}";
    license = lib.licenses.mit;
    # the JavaScript that npm serves, already compiled from TypeScript
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
    mainProgram = "carbium";
    inherit (nodejs.meta) platforms;
  };
})
