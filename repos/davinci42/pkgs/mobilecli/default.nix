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
          hash = "sha256-8hVKcAEFdajWeNJG0aPjGbpbAqKl4DayC/ChSl5aeAQ=";
        };
        aarch64-linux = {
          asset = "mobilecli-${finalAttrs.version}-linux-arm64.zip";
          hash = "sha256-gdM7cZa/UPlCRXIzSqXWxOZ2wDLBKaPKG8JHC5leSVw=";
        };
        aarch64-darwin = {
          asset = "mobilecli-${finalAttrs.version}-macos-arm64.zip";
          hash = "sha256-nTrOPn0U2m+OI0t6oESCxobCgR6ZE0RjXGnKyPRMonE=";
        };
      };
    };
  in
  {
    pname = "mobilecli";
    version = "1.0.30";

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
