{
  # keep-sorted start
  fetchFromGitHub,
  lib,
  python3Packages,
  # keep-sorted end
}: let
  pythonPackages = import ../../lib/mcp1-python-packages.nix {inherit lib;} python3Packages;
in
  pythonPackages.buildPythonPackage {
    pname = "canvas-api-mcp";
    version = "1.1.0";
    pyproject = true;

    src = fetchFromGitHub {
      owner = "JohannsenLum";
      repo = "canvas-api-mcp";
      rev = "v1.1.0";
      hash = "sha256-UcaeUDgblallyAYf/x0SA/xS68R+WDALMei4iFU+h9k=";
    };

    build-system = [pythonPackages.hatchling];

    dependencies = with pythonPackages; [
      # keep-sorted start
      fastmcp
      httpx
      pydantic
      pypdf
      python-docx
      python-pptx
      # keep-sorted end
    ];

    nativeCheckInputs = with pythonPackages; [
      # keep-sorted start
      pytest-asyncio
      pytestCheckHook
      respx
      # keep-sorted end
    ];

    pythonImportsCheck = ["canvas_api_mcp"];

    meta = with lib; {
      # keep-sorted start
      description = "MCP server for Canvas LMS: curated student tools plus a full API gateway";
      homepage = "https://github.com/JohannsenLum/canvas-api-mcp";
      license = licenses.mit;
      mainProgram = "canvas-api-mcp";
      platforms = platforms.unix;
      # keep-sorted end
    };
  }
