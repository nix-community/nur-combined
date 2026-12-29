{
  stdenvNoCC,
  fetchurl,
  lib,
}:
let
  version = "0.3.0";
  archMap = {
    "x86_64-linux" = {
      name = "x86_64";
      hash = "sha256-14blHGh3RNZQCbwKgzekM3IMZ6dC24604kLTp+7eCT8=";
    };
    "aarch64-linux" = {
      name = "aarch64";
      hash = "sha256-Wipw2sH9rQvPuceD+6tUTKE+7ziT7XRUzHKClct4ukQ=";
    };
  };
  currentArch =
    archMap.${stdenvNoCC.hostPlatform.system}
      or (throw "Unsupported system: ${stdenvNoCC.hostPlatform.system}");
  baseUrl = "https://github.com/akirco/pigma/releases/download/v${version}";
in
stdenvNoCC.mkDerivation {
  pname = "pigma";
  inherit version;
  src = fetchurl {
    url = "${baseUrl}/pigma-${currentArch.name}-unknown-linux-gnu.tar.gz";
    hash = currentArch.hash;
  };
  dontBuild = true;
  dontConfigure = true;
  sourceRoot = ".";
  installPhase = "install -Dm755 pigma $out/bin/pigma";

  meta = with lib; {
    description = "A NetEase Cloud Music (网易云音乐) or local audio playback TUI client built with Ratatui";
    homepage = "https://github.com/akirco/pigma";
    changelog = "https://github.com/akirco/pigma/releases/tag/v${version}";
    license = licenses.asl20;
    # required by NUR: the output is not built from source
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    mainProgram = "pigma";
    maintainers = [
      {
        name = "lorlike";
        github = "lorlike";
        githubId = 47685593;
      }
    ];
  };
}
