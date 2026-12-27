{
  buildPythonPackage,
  fetchPypi,
  lib,
  requests,
  setuptools,
}:

buildPythonPackage rec {
  pname = "finnhub-python";
  version = "2.4.30";
  pyproject = true;

  src = fetchPypi {
    pname = "finnhub_python";
    inherit version;
    hash = "sha256-IpG3qQXrNuPG3CvQb18EfvYx8CA0ebjXlQ4A9Pk8HNM=";
  };

  build-system = [ setuptools ];

  dependencies = [ requests ];

  pythonImportsCheck = [ "finnhub" ];

  meta = {
    description = "Finnhub API client";
    homepage = "https://finnhub.io/docs/api";
    license = lib.licenses.asl20;
  };
}
