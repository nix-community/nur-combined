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
          hash = "sha256-l9z2Ja8wheEVFE4GQUBWdNVFJioLc1d0sSB9ii3xTlo=";
        };
        aarch64-linux = {
          asset = "magpie-cli-linux-arm64";
          hash = "sha256-pznN4Euv5kfdJQTyEoeBtc/RMc6XPx9a1avh1TK45tM=";
        };
        aarch64-darwin = {
          asset = "magpie-cli-darwin-arm64";
          hash = "sha256-7d/k/l4xkCp4LBlNSIs64Vno6zap03uQp3MwcAOeh7M=";
        };
      };
    };
  in
  {
    pname = "magpie";
    version = "0.1.5910";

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
