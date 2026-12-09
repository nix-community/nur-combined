{
  lib,
  buildPythonPackage,
  fetchFromGitHub,
  hatchling,
  ipython,
  typing-extensions,
}:
buildPythonPackage rec {
  pname = "jupyter-mimetypes";
  version = "0.3.0";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "datalayer";
    repo = "jupyter-mimetypes";
    tag = "v${version}";
    hash = "sha256-XU0w8PAHhMQcK+e5an4Puk4jCOQ/R7SqGgnrvmfDmgk=";
  };

  build-system = [ hatchling ];

  dependencies = [
    ipython
    typing-extensions
  ];

  pythonImportsCheck = [ "jupyter_mimetypes" ];

  meta = {
    description = "Jupyter MIME types serialization and deserialization";
    homepage = "https://github.com/datalayer/jupyter-mimetypes";
    license = lib.licenses.bsd3;
  };
}
