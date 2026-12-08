{
  lib,
  fetchPypi,
  buildPythonPackage,
  flit-core,
  filelock,
  pexpect,
  pytest,
}:

buildPythonPackage (finalAttrs: {
  pname = "pytest-embedded";
  version = "2.12.0";
  pyproject = true;

  src = fetchPypi {
    pname = "pytest_embedded";
    inherit (finalAttrs) version;
    hash = "sha256-GGZ42THWEh77R93u2XYwedWkgOCYmVCN8dNlbWQ0J+Q=";
  };

  build-system = [
    flit-core
  ];

  dependencies = [
    filelock
    pexpect
    pytest
  ];

  pythonImportsCheck = [
    "pytest_embedded"
  ];

  meta = {
    description = "Pytest plugin that designed for embedded testing";
    homepage = "https://github.com/espressif/pytest-embedded";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ nagy ];
  };
})
