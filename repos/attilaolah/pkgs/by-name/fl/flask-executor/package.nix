{
  buildPythonPackage,
  flask,
  lib,
  setuptools,
  source,
}:
buildPythonPackage {
  pname = "flask-executor";
  inherit (source) version src;
  pyproject = true;

  build-system = [setuptools];

  dependencies = [flask];

  pythonImportsCheck = ["flask_executor"];

  meta = {
    description = "Easy-to-use wrapper for the concurrent.futures module in Flask";
    homepage = "https://github.com/dgarana/flask-executor";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
