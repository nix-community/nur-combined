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
          hash = "sha256-UzXeOjQfD3nySn7XHdezzLOLUfQEw2w+lGhF6jQkkng=";
        };
        aarch64-linux = {
          asset = "mobilecli-${finalAttrs.version}-linux-arm64.zip";
          hash = "sha256-MBKufSvklKj3LnTlip54j8O1inApr3KkM3QqrlMBen0=";
        };
        aarch64-darwin = {
          asset = "mobilecli-${finalAttrs.version}-macos-arm64.zip";
          hash = "sha256-XBISTC3z6Ggh4Pz79nNvcxEiB718GxCLTB2DE/vf8CA=";
        };
      };
    };
  in
  {
    pname = "mobilecli";
    version = "1.0.29";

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
