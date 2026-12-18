{
  lib,
  stdenv,
  fetchurl,
}:

let
  version = "0.4.7";

  sources = {
    x86_64-linux = {
      asset = "sculta-linux-x86_64-musl.tar.gz";
      hash = "sha256-Y3LDaP8v0sVSXUAO8XRuqHZWF8DA9wGAmTMCfW0Qfyk=";
    };
    aarch64-linux = {
      asset = "sculta-linux-aarch64-musl.tar.gz";
      hash = "sha256-IUqbR+v9zKHX4vFrASyPczAGY8gfhbeDOE0S8a5OUy0=";
    };
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "sculta: unsupported platform ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "sculta";
  inherit version;

  src = fetchurl {
    url = "https://github.com/wrong-nebula/sculta/releases/download/v${version}/${source.asset}";
    inherit (source) hash;
  };

  sourceRoot = ".";
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 sculta "$out/bin/sculta"
    install -Dm755 sculta-mcp "$out/bin/sculta-mcp"

    runHook postInstall
  '';

  meta = {
    description = "Pure-Rust headless 3D modeling engine with CLI and MCP server";
    homepage = "https://github.com/wrong-nebula/sculta";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "sculta";
    platforms = builtins.attrNames sources;
  };
}
