{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  gradle_9,
  jdk21,
  jdk21_headless,
  makeWrapper,
}:

let
  gradle = gradle_9.override { java = jdk21; };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "burpsuite-mcp-proxy";
  version = "1.0.0-unstable-2026-11-03";

  src = fetchFromGitHub {
    owner = "PortSwigger";
    repo = "mcp-proxy";
    rev = "4535adbf1624ae7943499071631d62769fec3c6c";
    hash = "sha256-hPvPd4et4dC9q5VtyKfUGqqdCMPCBWXudr1Q3pT82Ic=";
  };

  strictDeps = true;

  nativeBuildInputs = [
    gradle
    makeWrapper
  ];

  mitmCache = gradle.fetchDeps {
    pkg = finalAttrs.finalPackage;
    data = ./deps.json;
  };

  gradleBuildTask = "shadowJar";

  installPhase = ''
    runHook preInstall

    install -Dm644 build/libs/mcp-proxy-all.jar \
      "$out/share/java/mcp-proxy.jar"
    makeWrapper ${lib.getExe jdk21_headless} "$out/bin/burpsuite-mcp-proxy" \
      --add-flags "-jar $out/share/java/mcp-proxy.jar"

    runHook postInstall
  '';

  meta = {
    description = "Burp MCP SSE-to-stdio proxy";
    homepage = "https://github.com/PortSwigger/mcp-proxy";
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryBytecode
    ];
    license = lib.licenses.gpl3Only;
    mainProgram = "burpsuite-mcp-proxy";
    inherit (jdk21_headless.meta) platforms;
  };
})
