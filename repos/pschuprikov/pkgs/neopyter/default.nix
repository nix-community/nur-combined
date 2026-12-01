{ buildPythonPackage, fetchPypi, jupyterlab }:
buildPythonPackage rec {
  pname = "neopyter";
  version = "0.4.0";
  format = "wheel";

  src = fetchPypi {
    inherit pname version format;
    dist = "py3";
    python = "py3";
    sha256 = "6de6328871fe3d4c6c448d25d64473f174cfe49a9b756fb1bc6d4f35a5a566a3";
  };

  dependencies = [ jupyterlab ];
  pythonImportsCheck = [ "neopyter" ];
}
