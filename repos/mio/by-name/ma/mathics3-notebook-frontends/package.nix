{
  lib,
  fetchFromGitHub,
  python3Packages,
  callPackage,
}:
let
  mathicsCore = callPackage ../mathics-core/package.nix { };
in
python3Packages.buildPythonPackage {
  pname = "mathics3-notebook-frontends";
  version = "0-unstable-2026-12-11";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Frontend-notebooks";
    rev = "567291745a097b71ded4a342a19c2682e304130f";
    hash = "sha256-xolvJDgI4nuLQK4Q9s2oHE22tljnTVG75aacguHmWWI=";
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

  meta = {
    description = "Jupyter, JupyterLite, marimo, and Observable integrations for Mathics3";
    homepage = "https://github.com/Mathics3/Mathics3-Frontend-notebooks";
    license = lib.licenses.gpl3Plus;
  };
}
