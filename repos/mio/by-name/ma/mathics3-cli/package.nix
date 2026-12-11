{
  lib,
  fetchFromGitHub,
  fetchPypi,
  python3Packages,
  callPackage,
}:
let
  mathicsCore = callPackage ../mathics-core/package.nix { };
  mathicsPygments = callPackage ../mathics3-pygments/package.nix { };
  mathicsNetworkx = callPackage ../mathics3-module-networkx/package.nix { };
  termBackground = python3Packages.buildPythonPackage {
    pname = "term-background";
    version = "1.0.5";
    pyproject = true;
    src = fetchPypi {
      pname = "term_background";
      version = "1.0.5";
      hash = "sha256-UOQo379qM+UHbNeJikKnf8TFtg6AS1DFnonq16Iimb0=";
    };
    build-system = with python3Packages; [
      setuptools
      wheel
    ];
  };
in
python3Packages.buildPythonApplication {
  pname = "Mathics3-Frontend-CLI";
  version = "0-unstable-2026-12-09";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-Frontend-CLI";
    rev = "94f79098c95b87ad78ba60bdaca01cc3a3daa464";
    hash = "sha256-MoIlK81vQZR6QMX1HlG6tVA+sfC6gFdCkLLHRAT+Klw=";
  };

  build-system = with python3Packages; [
    setuptools
    pyyaml
    click
  ];
  dependencies = with python3Packages; [
    mathicsCore
    mathicsCore.passthru.mathics3Scanner
    mathicsPygments
    mathicsNetworkx
    click
    colorama
    columnize
    prompt-toolkit
    pygments
    termBackground
  ];
  pythonImportsCheck = [ "mathicsscript" ];

  meta = {
    description = "Terminal interface to Mathics3";
    homepage = "https://github.com/Mathics3/Mathics3-Frontend-CLI";
    license = lib.licenses.gpl3Plus;
    mainProgram = "mathicsscript";
  };
}
