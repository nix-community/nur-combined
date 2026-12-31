{
  buildNpmPackage,
  lib,
  source,
  versionCheckHook,
}:
buildNpmPackage {
  pname = "teamcity-mcp";
  version = lib.removePrefix "teamcity-mcp-v" source.version;
  inherit (source) src;

  npmDepsHash = "sha256-mM9Na2tD3ZzetIsbojelNTHLmxlSKIZ07KWngVJr9RE=";
  doCheck = true;
  doInstallCheck = true;
  checkPhase = ''
    runHook preCheck
    npm run test -- --runInBand
    runHook postCheck
  '';

  nativeInstallCheckInputs = [versionCheckHook];
  versionCheckProgram = "${placeholder "out"}/bin/teamcity-mcp";
  meta = {
    description = "MCP server for TeamCity";
    homepage = "https://github.com/Daghis/teamcity-mcp";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [attila];
    mainProgram = "teamcity-mcp";
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
