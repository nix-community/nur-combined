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
          hash = "sha256-qcT//hdQ4T5/NU+mj1m3DKbGPD4sUHpuM1+lZYp3Wyg=";
        };
        aarch64-linux = {
          asset = "ksud-aarch64-unknown-linux-musl";
          hash = "sha256-+DFbbyzHxp8ZmO6nYEvSp54S1aB6rYvsBO4dglgjo2Y=";
        };
        aarch64-darwin = {
          asset = "ksud-aarch64-apple-darwin";
          hash = "sha256-Dg25q8r0lRcj8S35tDZloAqgUIu5tQJCUy3yww5OTcw=";
        };
      };
    };
  in
  {
    pname = "ksud";
    version = "3.3.2";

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
