{
  buildPythonPackage,
  cython,
  fetchPypi,
  hatchling,
  lib,
  setuptools,
}:

buildPythonPackage rec {
  pname = "hatch-cython";
  version = "0.6.0";
  pyproject = true;

  src = fetchPypi {
    pname = "hatch_cython";
    inherit version;
    hash = "sha256-tkgLQXuRnrcTjhZl4RnbVwWFtIb6zGI+piyzAmQYrEw=";
  };

  build-system = [ hatchling ];

  dependencies = [
    cython
    hatchling
    setuptools
  ];

  pythonImportsCheck = [ "hatch_cython" ];

  meta = {
    description = "Cython build hook plugin for Hatch";
    homepage = "https://github.com/joshua-auchincloss/hatch-cython";
    license = lib.licenses.mit;
  };
}
