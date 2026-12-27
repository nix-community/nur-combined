{
  buildPythonPackage,
  decorator,
  fetchPypi,
  hatchling,
  lib,
  matplotlib,
  numpy,
  pandas,
  scikit-learn,
  scipy,
  tabulate,
}:

buildPythonPackage rec {
  pname = "ffn";
  version = "1.4.1";
  pyproject = true;

  src = fetchPypi {
    inherit pname version;
    hash = "sha256-RwwC/Ni+ihSLgDPpuA+xDd2OIQKxi5QTXARJLmMZd5o=";
  };

  build-system = [ hatchling ];

  dependencies = [
    decorator
    matplotlib
    numpy
    pandas
    scikit-learn
    scipy
    tabulate
  ];

  pythonImportsCheck = [ "ffn" ];

  meta = {
    description = "Financial functions for Python";
    homepage = "https://github.com/pmorissette/ffn";
    license = lib.licenses.mit;
  };
}
