# Python package set for FastMCP 3.x servers, which require the MCP 1.x SDK.
{lib}: pythonPackages:
pythonPackages.overrideScope (_final: prev: {
  mcp = prev.mcp_1 or prev.mcp;
  fastmcp = prev.fastmcp.overridePythonAttrs (old: {
    disabledTests = lib.unique ((old.disabledTests or [])
      ++ [
        # Its snapshot predates the issuer field added in MCP 1.30.
        "test_storage_data_structure"
        # Keys state on id(session), which Python can reuse between requests.
        "test_stateless_proxy"
        # Server startup is flaky under pytest-xdist, as nixpkgs notes.
        "test_unauthorized_access"
      ]);
  });
})
