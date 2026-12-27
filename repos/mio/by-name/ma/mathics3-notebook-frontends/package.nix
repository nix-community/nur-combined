{
  lib,
  fetchFromGitHub,
  python3Packages,
  callPackage,
  nix-update-script,
}:
let
  mathicsCore = callPackage ../mathics-core/package.nix { };
in
python3Packages.buildPythonPackage {
  pname = "mathics3-notebook-frontends";
  version = "1.0.0-unstable-2026-07-12";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Frontend-notebooks";
    rev = "99e79c2cee48db35baf62804cfeab663e2fdd606";
    hash = "sha256-1D5w5Yz5YdYKwN61j7UoQqROJvYUQ2xePCMs974hN1w=";
  };

  build-system = with python3Packages; [
    setuptools
    wheel
    packaging
  ];
  dependencies = with python3Packages; [
    mathicsCore
    setuptools
    requests
    urllib3
    chardet_5
    charset-normalizer
  ];
  pythonImportsCheck = [ "mathics3_kernel.frontend" ];

  passthru.updateScript = nix-update-script {
    attrPath = "mathics3-notebook-frontends";
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "Jupyter, JupyterLite, marimo, and Observable integrations for Mathics3";
    homepage = "https://github.com/Mathics3/Mathics3-Frontend-notebooks";
    license = lib.licenses.gpl3Plus;
  };
}
