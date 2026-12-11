{
  lib,
  fetchFromGitHub,
  python3Packages,
  callPackage,
}:
let
  notebookFrontends = callPackage ../mathics3-notebook-frontends/package.nix { };
  mathicsPygments = callPackage ../mathics3-pygments/package.nix { };
in
python3Packages.buildPythonApplication {
  pname = "Mathics3-Frontend-jupyter";
  version = "0-unstable-2026-11-29";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Frontend-jupyter";
    rev = "fd7afbe24ef14dfb44151a1b4d26ecbcfac2edf7";
    hash = "sha256-Wg6eGm25tlZvMJJC9VdxdCBIHtAl/V6ShIm7vXK1xNM=";
  };

  build-system = with python3Packages; [
    setuptools
    wheel
    packaging
  ];
  dependencies = with python3Packages; [
    notebookFrontends
    jupyter
    jupyter-client
    jupyterlab
    mathicsPygments
  ];
  pythonImportsCheck = [ "mathics3_jupyter_kernel" ];

  meta = {
    description = "Jupyter kernel integration for Mathics3";
    homepage = "https://github.com/Mathics3/Mathics3-Frontend-jupyter";
    license = lib.licenses.gpl3Plus;
    mainProgram = "install-mathics3-jupyter-kernel";
  };
}
