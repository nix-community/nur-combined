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
          hash = "sha256-HQXjXTkHrtcc5vDkXLSB2zit5NGwta46x6rodqlzJws=";
        };
        aarch64-linux = {
          asset = "magpie-cli-linux-arm64";
          hash = "sha256-0Gw//XKGZV2O2TMRDyFGaI/X4UJaXFx4MTrVitRLqwM=";
        };
        aarch64-darwin = {
          asset = "magpie-cli-darwin-arm64";
          hash = "sha256-cMpkvIcxNC6vxlUGN+3rjgYxm16KI2J3zIbsODiGF0s=";
        };
      };
    };
  in
  {
    pname = "magpie";
    version = "0.1.6649";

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
