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
        "cli-v(.*)"
      ];
      assets = {
        x86_64-linux = {
          asset = "ardia-cli-${finalAttrs.version}-linux-x64.tar.gz";
          hash = "sha256-aEYh/dCG/nXzljqf520rT26klx0vRFgtoxzY2/8iVPM=";
        };
        aarch64-darwin = {
          asset = "ardia-cli-${finalAttrs.version}-macos-arm64.tar.gz";
          hash = "sha256-K0FZ7d6t/RTmXvQfa6vex3KCkGTzj94Yj9a7mYNAqR0=";
        };
      };
    };
  in
  {
    pname = "ardia-cli";
    version = "0.10.0";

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
