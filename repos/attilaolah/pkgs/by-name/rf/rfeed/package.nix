{
  buildPythonPackage,
  lib,
  setuptools,
  source,
}:
buildPythonPackage {
  pname = "rfeed";
  inherit (source) version src;
  pyproject = true;

  build-system = [setuptools];

  pythonImportsCheck = ["rfeed"];

  meta = {
    description = "Library to generate RSS 2.0 feeds in Python";
    homepage = "https://github.com/svpino/rfeed";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
