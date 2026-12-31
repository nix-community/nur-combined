{
  buildNpmPackage,
  lib,
  source,
}:
buildNpmPackage {
  pname = "bitbucket-mcp";
  version = lib.removePrefix "v" source.version;
  inherit (source) src;

  npmDepsHash = "sha256-7hq+Jtrx1iK6ut3Iaim9fbL7w4/bBpDKpCsMx5aGWZQ=";
  doCheck = true;
  checkPhase = ''
    runHook preCheck
    npm run test
    runHook postCheck
  '';

  meta = {
    description = "MCP server for Bitbucket";
    homepage = "https://github.com/MatanYemini/bitbucket-mcp";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [attila];
    mainProgram = "bitbucket-mcp";
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
