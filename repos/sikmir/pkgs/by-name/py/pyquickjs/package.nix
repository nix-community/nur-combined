{
  lib,
  python3Packages,
  fetchFromGitHub,
}:

python3Packages.buildPythonPackage (finalAttrs: {
  pname = "pyquickjs";
  version = "1.24.4.4";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "hjdhnx";
    repo = "pyquickjs";
    tag = "pyquickjs-${finalAttrs.version}";
    hash = "sha256-TDWN33S2MMe1uXMva3ammkXpJ15TWAW+tjagxdmMT/Q=";
  };

  build-system = with python3Packages; [
#    cython
    poetry-core
    setuptools
  ];

  nativeCheckInputs = with python3Packages; [
    pytestCheckHook
  ];

  meta = {
    description = "Wrapping the quickjs C library";
    homepage = "https://github.com/hjdhnx/pyquickjs";
    license = lib.licenses.mit;
    maintainers = [ lib.maintainers.sikmir ];
  };
})
