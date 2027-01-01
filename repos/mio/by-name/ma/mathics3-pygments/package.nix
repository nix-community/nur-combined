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
  pname = "Mathics3_pygments";
  version = "10.0.0-unstable-2026-12-31";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Mathics3";
    repo = "Mathics3-pygments";
    rev = "26e234a14a001b57714d2aef7e60a83bf91a7095";
    hash = "sha256-tiWaO0ExGpvszZpahOcEWRLYm18RDPJQU8kgUK5bcq4=";
  };

  build-system = with python3Packages; [
    setuptools
    wheel
    pyyaml
    click
  ];
  dependencies = with python3Packages; [
    pygments
    mathicsCore.passthru.mathics3Scanner
    click
  ];
  pythonImportsCheck = [ "mathics_pygments" ];

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "Pygments lexer for Mathematica and Wolfram Language";
    homepage = "https://github.com/Mathics3/Mathics3-pygments";
    license = lib.licenses.mit;
  };
}
