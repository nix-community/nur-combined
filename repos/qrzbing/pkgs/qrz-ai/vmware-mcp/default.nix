{
  fetchFromGitHub,
  lib,
  python3Packages,
}:

python3Packages.buildPythonApplication (finalAttrs: {
  pname = "vmware-mcp";
  version = "0-unstable-2026-01-15";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "ZacharyZcR";
    repo = "vmware-mcp";
    rev = "5b4f4c2119445f05ae28d34075424d32c56cc66c";
    hash = "sha256-PgHhPg0+baswHniA0UGguEowR+7w/TqnNYI+aZX50a4=";
  };

  build-system = [ python3Packages.hatchling ];

  dependencies = with python3Packages; [
    httpx
    # vmware-mcp uses the MCP SDK 1.x low-level Server API.
    mcp_1
  ];

  pythonImportsCheck = [ "vmware_mcp.server" ];

  passthru.nixUpdateArgs = [ "--version=branch" ];

  meta = {
    description = "MCP server for controlling VMware Workstation Pro";
    homepage = "https://github.com/ZacharyZcR/vmware-mcp";
    license = lib.licenses.mit;
    mainProgram = "vmware-mcp";
    platforms = lib.platforms.linux;
  };
})
