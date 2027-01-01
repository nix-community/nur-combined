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
  pname = "mathics3-frontend-notebooks";
  version = "1.0.0-unstable-2026-12-30";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Frontend-notebooks";
    rev = "4db029c6fbfb58a8ea7d3e244b1b6428bda0e750";
    hash = "sha256-yYhvE6qNkxQZemKf17F6REr9OLcM6Qb8ZIxfxfMV8RQ=";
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
