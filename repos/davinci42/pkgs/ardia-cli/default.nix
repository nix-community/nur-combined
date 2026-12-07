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
          hash = "sha256-+CCj5P60Gs+cchwreqTnwBWL9vLQVOTLDE8ClsAUUKU=";
        };
        aarch64-darwin = {
          asset = "ardia-cli-${finalAttrs.version}-macos-arm64.tar.gz";
          hash = "sha256-OO/D0KGMW2ZLksxLipUHL+e8MobMhmxgrGqUq+uxlbE=";
        };
      };
    };
  in
  {
    pname = "ardia-cli";
    version = "0.7.0";

    inherit (release) src passthru;

    nativeBuildInputs = lib.optionals stdenvNoCC.hostPlatform.isLinux [ autoPatchelfHook ];

    dontBuild = true;
    dontStrip = true;
    dontFixup = stdenvNoCC.hostPlatform.isDarwin;

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/bin" "$out/libexec"
      cp -a bin/ardia bin/ardia-libc.so "$out/bin/"
      cp -a libexec/esbuild "$out/libexec/"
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
