{
  fetchFromGitHub,
  lib,
  nix-update-script,

  # python packages
  callPackage,
  buildPythonPackage,
  hatchling,
  setuptools,
  fastmcp,
  fastmcp-slim,
  kagiapi ? callPackage ./kagiapi.nix { },
  mcp,
  mcp_1 ? mcp,
  pydantic,
  python-dateutil,
}:
let
  # fastmcp is broken with mcp 2.x
  fastmcp' =
    (fastmcp.override {
      fastmcp-slim = fastmcp-slim.override { mcp = mcp_1; };
    }).overridePythonAttrs
      {
        # the tests compare exact snapshots of mcp's models, which break on mcp
        # updates, and pull in heavy test-only dependencies such as anthropic
        doCheck = false;
      };
in
buildPythonPackage (final: {
  pname = "kagimcp";
  version = "0.1.5-unstable-2026-12-08";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "kagisearch";
    repo = "kagimcp";
    rev = "750069686db0e2d8506305805f39e2c59309c9d0";
    hash = "sha256-PKgdsaztRgqNy01888JtZt/d8BKw27ysDEuzvBK/ACw=";
  };

  build-system = [
    setuptools
    hatchling
  ];

  pythonRelaxDeps = true;
  dependencies = [
    fastmcp'
    kagiapi
    mcp_1
    pydantic
    python-dateutil
  ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--commit"
      "--version=branch=main"
      final.pname
    ];
  };

  meta = {
    description = "Model Context Protocol (MCP) server for Kagi Search";
    mainProgram = "kagimcp";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
    homepage = "https://github.com/kagisearch/kagimcp";
    changelog = "https://github.com/kagisearch/kagimcp/releases/tag/v${final.version}";
  };
})
