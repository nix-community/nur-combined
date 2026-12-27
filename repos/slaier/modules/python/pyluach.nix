{
  buildPythonPackage,
  fetchPypi,
  flit-core,
  lib,
}:

buildPythonPackage rec {
  pname = "pyluach";
  version = "2.3.0";
  pyproject = true;

  src = fetchPypi {
    inherit pname version;
    hash = "sha256-7G4wZp0d9QycoWBIbaRKgZW7THpdPVM5kNDFsDrM0oE=";
  };

  build-system = [ flit-core ];

  pythonImportsCheck = [ "pyluach" ];

  meta = {
    description = "Hebrew calendar and date conversion library";
    homepage = "https://github.com/simlist/pyluach";
    license = lib.licenses.mit;
  };
}
