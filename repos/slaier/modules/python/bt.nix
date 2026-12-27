{
  buildPythonPackage,
  fetchPypi,
  ffn,
  hatch-cython,
  hatchling,
  lib,
  pyprind,
  setuptools,
  tqdm,
}:

buildPythonPackage rec {
  pname = "bt";
  version = "1.4.1";
  pyproject = true;

  src = fetchPypi {
    inherit pname version;
    hash = "sha256-j/MLlUfI8WN9umkY/cLow6Wox0d9bs5P4cpeSW7NMXM=";
  };

  build-system = [
    hatch-cython
    hatchling
    setuptools
  ];

  dependencies = [
    ffn
    pyprind
    tqdm
  ];

  pythonImportsCheck = [ "bt" ];

  meta = {
    description = "A flexible backtesting framework for Python";
    homepage = "https://github.com/pmorissette/bt";
    license = lib.licenses.mit;
  };
}
