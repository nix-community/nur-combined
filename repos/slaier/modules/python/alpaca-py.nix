{
  buildPythonPackage,
  fetchPypi,
  lib,
  msgpack,
  poetry-core,
  poetry-dynamic-versioning,
  pandas,
  pydantic,
  requests,
  sseclient-py,
  typing-extensions,
  websockets,
}:

buildPythonPackage rec {
  pname = "alpaca-py";
  version = "0.45.0";
  pyproject = true;

  src = fetchPypi {
    pname = "alpaca_py";
    inherit version;
    hash = "sha256-ibOeKbc047sTgyaREmNmtFCJmFEeQvZhWfqlR/lJMlY=";
  };

  build-system = [
    poetry-core
    poetry-dynamic-versioning
  ];

  dependencies = [
    msgpack
    pandas
    pydantic
    requests
    sseclient-py
    typing-extensions
    websockets
  ];

  pythonImportsCheck = [ "alpaca" ];

  meta = {
    description = "Official Python SDK for Alpaca APIs";
    homepage = "https://github.com/alpacahq/alpaca-py";
    license = lib.licenses.asl20;
  };
}
