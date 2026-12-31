# https://github.com/NixOS/nixpkgs/pull/567590
{
  buildPythonPackage,
  lib,
  mock,
  pytestCheckHook,
  setuptools,
  source,
  webassets,
}:
buildPythonPackage {
  pname = "dukpy";
  inherit (source) version src;
  pyproject = true;

  build-system = [setuptools];

  nativeCheckInputs = [
    mock
    pytestCheckHook
    webassets
  ];

  preCheck = ''
    rm -r dukpy
  '';

  pythonImportsCheck = ["dukpy"];

  meta = {
    description = "Simple JavaScript interpreter for Python";
    homepage = "https://github.com/amol-/dukpy";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [attila];
    mainProgram = "dukpy";
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
