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
          hash = "sha256-0v3NMn8WN19uZXg6aSWUG52rTlRUicc3yyYLgdUJvR4=";
        };
        aarch64-linux = {
          asset = "magpie-cli-linux-arm64";
          hash = "sha256-Gj3aDlBk2G4/GKR9gqzFuQ4e/iOBjUOlaF9myoWZPak=";
        };
        aarch64-darwin = {
          asset = "magpie-cli-darwin-arm64";
          hash = "sha256-TAYYI0foY30R75xVjEKZYUzomj1d0qSh3L1zi5+Q6iA=";
        };
      };
    };
  in
  {
    pname = "magpie";
    version = "0.1.5662";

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
