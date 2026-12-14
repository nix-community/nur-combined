{
  lib,
  fetchPypi,
  buildPythonPackage,
  setuptools,
  cryptography,
  dnspython,
  nassl,
  pydantic,
  tls-parser,
}:

buildPythonPackage rec {
  pname = "sslyze";
  version = "7.0.1";
  format = "setuptools";

  src = fetchPypi {
    inherit pname version;
    hash = "sha256-fA5p6Fp6T1OGBHZCNxDT6595gsASF1vYUM1F/CQGzz0=";
  };

  build-system = [ setuptools ];

  dependencies = [
    nassl
    cryptography
    tls-parser
    pydantic
    dnspython
  ];

  # The test suite scans public servers (www.google.com, badssl.com, ...) and the
  # sdist is missing the `tests.python_tls_server` helper, so it cannot run offline.
  doCheck = false;

  pythonImportsCheck = [ "sslyze" ];

  meta = with lib; {
    description = "Fast and powerful SSL/TLS scanning library";
    homepage = "https://github.com/nabla-c0d3/sslyze";
    changelog = "https://github.com/nabla-c0d3/sslyze/releases";
    license = licenses.agpl3Plus;
    maintainers = [ ];
    mainProgram = "sslyze";
    platforms = platforms.unix;
  };
}
