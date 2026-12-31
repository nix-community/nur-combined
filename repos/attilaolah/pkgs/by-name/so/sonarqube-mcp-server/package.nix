{
  lib,
  stdenvNoCC,
  runtimeShell,
  jdk21_headless,
  source,
}:
stdenvNoCC.mkDerivation {
  pname = "sonarqube-mcp-server";
  inherit (source) version src;
  dontUnpack = true;

  installPhase = ''
    runHook preInstall
    install -Dm644 $src $out/libexec/sonarqube-mcp-server.jar
    mkdir -p $out/bin
    cat > $out/bin/sonarqube-mcp-server <<EOF
    #!${runtimeShell}
    set -eu
    export STORAGE_PATH="\''${STORAGE_PATH:-\''${XDG_STATE_HOME:-\$HOME/.local/state}/sonarqube-mcp-server}"
    mkdir -p "\$STORAGE_PATH"
    exec ${jdk21_headless}/bin/java -jar $out/libexec/sonarqube-mcp-server.jar "\$@"
    EOF
    chmod +x $out/bin/sonarqube-mcp-server
    runHook postInstall
  '';

  meta = {
    description = "MCP server for SonarQube";
    homepage = "https://github.com/SonarSource/sonarqube-mcp-server";
    license = lib.licenses.unfreeRedistributable;
    mainProgram = "sonarqube-mcp-server";
    maintainers = [lib.maintainers.attila];
    sourceProvenance = [lib.sourceTypes.binaryBytecode];
  };
}
