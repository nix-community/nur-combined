{
  lib,
  stdenvNoCC,
  unzip,
  versionCheckHook,
  fetchGithubRelease,
}:
stdenvNoCC.mkDerivation (
  finalAttrs:
  let
    release = fetchGithubRelease {
      owner = "mobile-next";
      repo = "mobilecli";
      tag = finalAttrs.version;
      attrPath = "mobilecli";
      assets = {
        x86_64-linux = {
          asset = "mobilecli-${finalAttrs.version}-linux-amd64.zip";
          hash = "sha256-nLVohIdJsGchsjBO391QGXX+G91uUP99FOvSpYtngVQ=";
        };
        aarch64-linux = {
          asset = "mobilecli-${finalAttrs.version}-linux-arm64.zip";
          hash = "sha256-JO1phMolBJTIlNUrIMspNOotiLCbY+orPDcEH8YN4GA=";
        };
        aarch64-darwin = {
          asset = "mobilecli-${finalAttrs.version}-macos-arm64.zip";
          hash = "sha256-WUrYkMW2v6MBoqztSgyVoDg6G8k9v9DxsWbrEj8QIa4=";
        };
      };
    };
  in
  {
    pname = "mobilecli";
    version = "1.0.31";

    inherit (release) src passthru;

    nativeBuildInputs = [ unzip ];
    sourceRoot = ".";

    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 mobilecli "$out/bin/mobilecli"
      runHook postInstall
    '';

    nativeInstallCheckInputs = [ versionCheckHook ];
    doInstallCheck = true;

    meta = {
      description = "Universal CLI for controlling iOS and Android devices";
      homepage = "https://github.com/mobile-next/mobilecli";
      changelog = "https://github.com/mobile-next/mobilecli/releases/tag/${finalAttrs.version}";
      license = lib.licenses.fsl11Asl20;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      inherit (release) platforms;
      mainProgram = "mobilecli";
    };
  }
)
