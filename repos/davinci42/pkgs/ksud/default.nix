{
  lib,
  stdenvNoCC,
  versionCheckHook,
  fetchGithubRelease,
}:
stdenvNoCC.mkDerivation (
  finalAttrs:
  let
    release = fetchGithubRelease {
      owner = "tiann";
      repo = "KernelSU";
      tag = "v${finalAttrs.version}";
      attrPath = "ksud";
      assets = {
        x86_64-linux = {
          asset = "ksud-x86_64-unknown-linux-musl";
          hash = "sha256-KbUPlGo8xAsErvPdWHra0if+D3Dt+cVrAshEefCw6VQ=";
        };
        aarch64-linux = {
          asset = "ksud-aarch64-unknown-linux-musl";
          hash = "sha256-LqR/rQDV2d5MSv/Z5zPvG6UKn5fBD+ULdnog+hA9WBo=";
        };
        aarch64-darwin = {
          asset = "ksud-aarch64-apple-darwin";
          hash = "sha256-bMrc96kD99vOrgU9F5NyLhiuQBq/3Tm5a/lmFlijxO0=";
        };
      };
    };
  in
  {
    pname = "ksud";
    version = "3.3.1";

    inherit (release) src passthru;

    dontUnpack = true;
    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 "$src" "$out/bin/ksud"
      runHook postInstall
    '';

    nativeInstallCheckInputs = [ versionCheckHook ];
    doInstallCheck = true;

    meta = {
      description = "KernelSU CLI for non-Android hosts";
      homepage = "https://github.com/tiann/KernelSU";
      changelog = "https://github.com/tiann/KernelSU/releases/tag/v${finalAttrs.version}";
      license = lib.licenses.gpl3Only;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      inherit (release) platforms;
      mainProgram = "ksud";
    };
  }
)
