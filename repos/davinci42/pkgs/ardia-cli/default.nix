{
  lib,
  stdenvNoCC,
  autoPatchelfHook,
  versionCheckHook,
  fetchGithubRelease,
}:
stdenvNoCC.mkDerivation (
  finalAttrs:
  let
    release = fetchGithubRelease {
      owner = "ardia-browser";
      repo = "plugins";
      tag = "cli-v${finalAttrs.version}";
      attrPath = "ardia-cli";
      extraUpdateArgs = [
        "--version-regex"
        "cli-v([0-9]+\\.[0-9]+\\.[0-9]+)"
      ];
      assets = {
        x86_64-linux = {
          asset = "ardia-cli-${finalAttrs.version}-linux-x64.tar.gz";
          hash = "sha256-PkxVPoN198Olj7xaD1edgmgFAXdlI/Urgxjlg4YQaWQ=";
        };
        aarch64-linux = {
          asset = "ardia-cli-${finalAttrs.version}-linux-arm64.tar.gz";
          hash = "sha256-vjzL0y2xWg1AcUcuPuJbZQjCW/nCbkEmQ9KLaZrA9dg=";
        };
        aarch64-darwin = {
          asset = "ardia-cli-${finalAttrs.version}-macos-arm64.tar.gz";
          hash = "sha256-DKAYMRUTOigvSNDP+mYIWNXCpaSGzr3K203Sj/k1Z2w=";
        };
      };
    };
  in
  {
    pname = "ardia-cli";
    version = "0.12.1";

    inherit (release) src passthru;

    nativeBuildInputs = lib.optionals stdenvNoCC.hostPlatform.isLinux [ autoPatchelfHook ];

    dontBuild = true;
    dontStrip = true;
    dontFixup = stdenvNoCC.hostPlatform.isDarwin;

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/bin" "$out/libexec"
      cp -a bin/. "$out/bin/"
      cp -a libexec/. "$out/libexec/"
      runHook postInstall
    '';

    nativeInstallCheckInputs = [ versionCheckHook ];
    doInstallCheck = true;

    meta = {
      description = "Command-line interface for driving Ardia browser";
      homepage = "https://ardia.dev/cli/";
      changelog = "https://github.com/ardia-browser/plugins/releases/tag/cli-v${finalAttrs.version}";
      license = lib.licenses.asl20;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      inherit (release) platforms;
      mainProgram = "ardia";
    };
  }
)
