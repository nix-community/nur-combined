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
      owner = "yetone";
      repo = "magpie-releases";
      tag = "v${finalAttrs.version}";
      attrPath = "magpie";
      assets = {
        x86_64-linux = {
          asset = "magpie-cli-linux-amd64";
          hash = "sha256-DqWq0NwwIJrdv0R8V/aZJEkX7FoEm85rm+F8L5K2CgE=";
        };
        aarch64-linux = {
          asset = "magpie-cli-linux-arm64";
          hash = "sha256-BRQp0mhOc0l+SJX75greV0HT8ghJjNO+KjPIlaMkyvA=";
        };
        aarch64-darwin = {
          asset = "magpie-cli-darwin-arm64";
          hash = "sha256-jn15kBlW+9sAsTkBXbEr+vpIb8xdo28IgbVK4/pC5YQ=";
        };
      };
    };
  in
  {
    pname = "magpie";
    version = "0.1.7929";

    inherit (release) src passthru;

    dontUnpack = true;
    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 "$src" "$out/bin/magpie"
      runHook postInstall
    '';

    nativeInstallCheckInputs = [ versionCheckHook ];
    doInstallCheck = true;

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
