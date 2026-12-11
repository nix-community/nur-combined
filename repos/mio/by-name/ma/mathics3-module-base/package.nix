{
  lib,
  fetchFromGitHub,
  python3Packages,
}:

python3Packages.buildPythonPackage {
  pname = "Mathics3-Module-Base";
  version = "0-unstable-2026-04-20";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Module-Base";
    rev = "4c214a262a66702ebdd36756ec8063f3a9755bc5";
    hash = "sha256-uKd08sf41WWYq4yLB5b0IqgFFaAGyIBShYl9dsELiys=";
  };

  build-system = [ python3Packages.setuptools ];

  # Mathics modules are installed as separate distributions below the shared
  # pymathics namespace; extend its path so all installed modules stay visible.
  postPatch = ''
    substituteInPlace pymathics/__init__.py \
      --replace-fail 'from pymathics.version import __version__' \
        'from pkgutil import extend_path; __path__ = extend_path(__path__, __name__); from pymathics.version import __version__'
  '';

  pythonImportsCheck = [ "pymathics" ];

  meta = {
    description = "Base package for Mathics3 Python modules";
    homepage = "https://github.com/Mathics3/Mathics3-Module-Base";
    license = lib.licenses.gpl3Plus;
  };
}
