{
  lib,
  buildPythonPackage,
  fetchPypi,
  srtp,
  openssl,
  cffi,
  setuptools,
  wheel,
  coverage,
}:

buildPythonPackage (finalAttrs: {
  pname = "pylibsrtp";
  version = "1.1.0";
  pyproject = true;

  src = fetchPypi {
    inherit (finalAttrs) pname version;
    hash = "sha256-6Y1l8bw/GsMovHixnSo49vAbki0vC4to/GNxpreeB/4=";
  };

  buildInputs = [
    srtp
    openssl
  ];

  build-system = [
    cffi
    setuptools
    wheel
  ];

  dependencies = [
    cffi
  ];

  optional-dependencies = {
    dev = [
      coverage
    ];
  };

  pythonImportsCheck = [
    "pylibsrtp"
  ];

  meta = {
    description = "Python wrapper around the libsrtp library";
    homepage = "https://github.com/aiortc/pylibsrtp";
    license = lib.licenses.bsd3;
    maintainers = with lib.maintainers; [ nagy ];
  };
})
