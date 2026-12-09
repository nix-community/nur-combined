{
  lib,
  stdenvNoCC,
  fetchGithubRelease,
}:
stdenvNoCC.mkDerivation (
  finalAttrs:
  let
    release = fetchGithubRelease {
      owner = "yetone";
      repo = "magpie-releases";
      tag = "v${finalAttrs.version}";
      attrPath = "magpie";
      assets = {
        x86_64-linux = {
          asset = "magpie-cli-linux-amd64";
          hash = "sha256-UoNyAvgB0waAQZ7e+ObLkHbHTckJNQC4FOJFcLMQ4zw=";
        };
        aarch64-linux = {
          asset = "magpie-cli-linux-arm64";
          hash = "sha256-1C2eQZtUxaYTgACeWeKIYler6r2LsTdfbp5jv/HfTSw=";
        };
        aarch64-darwin = {
          asset = "magpie-cli-darwin-arm64";
          hash = "sha256-W7lEoaoUg3p+1WAFPsNOB0l6g+6pvumQCyxGlmXY0Fg=";
        };
      };
    };
  in
  {
    pname = "magpie";
    version = "0.1.6028";

    inherit (release) src passthru;

    dontUnpack = true;
    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 "$src" "$out/bin/magpie"
      runHook postInstall
    '';

    meta = {
      description = "Local AI model gateway and agent configuration manager";
      homepage = "https://github.com/yetone/magpie";
      license = lib.licenses.mit;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      inherit (release) platforms;
      mainProgram = "magpie";
    };
  }
)
