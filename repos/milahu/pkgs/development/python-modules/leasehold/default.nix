{
  lib,
  # python3Packages,
  buildPythonApplication,
  hatchling,
  pydantic,
  mcp,
  fetchFromGitHub,
  nix-update-script,
}:

buildPythonApplication (finalAttrs: {
  pname = "leasehold";
  version = "0.4.0";
  pyproject = true;
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "chalkworth";
    repo = "leasehold";
    tag = "v${finalAttrs.version}";
    hash = "sha256-fxnQ4CTdd5V2xP/2mxAUo2S63Q7udYAhB9XYn69lpQU=";
  };

  build-system = [
    hatchling
  ];

  dependencies = [
    pydantic
  ];

  optional-dependencies = {
    mcp = [
      mcp
    ];
  };

  pythonImportsCheck = [
    "leasehold"
  ];

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Run several coding agents on one Linux machine without it grinding to a halt: leases, sizing and rootless cgroup containment for heavy commands";
    homepage = "https://github.com/chalkworth/leasehold";
    changelog = "https://github.com/chalkworth/leasehold/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.asl20;
    maintainers = with lib.maintainers; [ ];
    mainProgram = "leasehold";
  };
})
